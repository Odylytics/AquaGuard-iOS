//
//  LiveAlertActivityManager.swift
//  AquaGuard
//
//  Chủ sở hữu DUY NHẤT của Live Activity trên màn khoá / Dynamic Island.
//
//  Hai nguồn cùng đổ vào đây:
//    • `FloodWatchService`  → phần cảnh báo ngập
//    • `RescueWatchService` → phần cứu hộ đang tới
//
//  Mỗi bên chỉ biết phần của mình và gọi `setFlood` / `setRescue`; việc gộp,
//  dựng, cập nhật hay kết thúc activity nằm trọn ở đây. Để hai bên tự gọi
//  `Activity.request` thì sớm muộn cũng có hai thẻ chồng nhau trên màn khoá.
//
//  Ba giới hạn của ActivityKit phải tôn trọng:
//
//    • NGÂN SÁCH CẬP NHẬT. iOS bóp số lần một app được cập nhật activity, nên
//      chỉ đẩy khi nội dung THỰC SỰ đổi.
//    • CHỈ BẮT ĐẦU ĐƯỢC TỪ TIỀN CẢNH. Nước có thể dâng lúc máy đang khoá; khi
//      đó `Activity.request` ném `.visibility`. Giữ lại nội dung và dựng ngay
//      khi người dùng mở app.
//    • SỐ ĐO CŨ. App bị tắt thì activity vẫn nằm đó với con số cuối. Mỗi lần
//      cập nhật đều đặt `staleDate` để widget tự chuyển sang trạng thái "số
//      liệu đã cũ" thay vì nói dối người dùng.
//

import ActivityKit
import Foundation
import UIKit

@MainActor
final class LiveAlertActivityManager {

    static let shared = LiveAlertActivityManager()

    /// Sau ngần này không có tin mới thì widget coi là số liệu đã cũ. Bằng vài
    /// nhịp poll — đủ để chịu một lần mất mạng, không đủ để người dùng tin vào
    /// một con số từ đời nào.
    private static let staleAfter: TimeInterval = 75

    private var activity: Activity<AquaGuardActivityAttributes>?
    private var lastState: AquaGuardActivityAttributes.ContentState?

    /// Nội dung hiện tại của từng phần. Nguồn nào chưa có tin thì để `nil`.
    private var flood: FloodSection?
    private var rescue: RescueSection?

    /// Chờ app lên tiền cảnh để dựng (xem ghi chú `.visibility` ở đầu file).
    private var pendingState: AquaGuardActivityAttributes.ContentState?

    private init() {
        NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in LiveAlertActivityManager.shared.retryPendingStart() }
        }
    }

    // MARK: - Hai cửa vào

    /// `FloodWatchService` gọi. `nil` = hết báo động ngập.
    func setFlood(_ section: FloodSection?) {
        flood = section
        sync()
    }

    /// `RescueWatchService` gọi. `nil` = không còn yêu cầu cứu hộ nào đang chạy.
    func setRescue(_ section: RescueSection?) {
        rescue = section
        sync()
    }

    // MARK: - Gộp và đẩy

    private func sync() {
        let state = AquaGuardActivityAttributes.ContentState(
            flood: flood,
            rescue: rescue,
            languageCode: LanguageManager.shared.current.rawValue
        )

        guard !state.isEmpty else {
            endActivity()
            return
        }

        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            print("[LiveAlert] ⚠️ Live Activities đang TẮT — bật ở Cài đặt → AquaGuard, và Cài đặt → Face ID & Mật mã → Live Activities")
            return
        }

        if activity == nil {
            // Còn đang chờ mở app thì ít nhất giữ nội dung mới nhất, để lúc
            // dựng được không hiện ra một con số đã cũ mấy phút.
            if pendingState != nil { pendingState = state }
            start(state)
        } else {
            update(state)
        }
    }

    private func start(_ state: AquaGuardActivityAttributes.ContentState) {
        do {
            activity = try Activity.request(
                attributes: AquaGuardActivityAttributes(startedAt: Date()),
                content: .init(state: state, staleDate: Date().addingTimeInterval(Self.staleAfter))
            )
            lastState = state
            pendingState = nil
            print("[LiveAlert] ✅ Bắt đầu — ngập:\(state.flood != nil) cứu hộ:\(state.rescue != nil)")
        } catch ActivityAuthorizationError.visibility {
            pendingState = state
            print("[LiveAlert] ⏸ App đang ở nền, chưa dựng được — sẽ thử lại khi mở app")
        } catch ActivityAuthorizationError.denied {
            print("[LiveAlert] ❌ Người dùng đã tắt Live Activities cho AquaGuard")
        } catch {
            // In cả kiểu lỗi thô: `localizedDescription` của ActivityKit hay
            // rỗng, mà đây là chỗ khó chẩn đoán từ xa.
            print("[LiveAlert] ❌ Không bắt đầu được: \(error) — \(error.localizedDescription)")
        }
    }

    private func update(_ state: AquaGuardActivityAttributes.ContentState) {
        guard let activity else { return }
        if let lastState, isEquivalent(lastState, state) { return }

        // Chỉ ngắt lời người dùng khi có tin thật sự mới: nước leo lên mức nặng
        // hơn, hoặc cứu hộ vừa tới nơi. Nước nhích trong cùng mức, hay khoảng
        // cách giảm dần, thì cập nhật im lặng.
        let alert = alertConfiguration(from: lastState, to: state)

        lastState = state
        let content = ActivityContent(
            state: state,
            staleDate: Date().addingTimeInterval(Self.staleAfter)
        )
        Task {
            if let alert {
                await activity.update(content, alertConfiguration: alert)
            } else {
                await activity.update(content)
            }
        }
    }

    private func endActivity() {
        pendingState = nil
        guard let activity else { return }
        self.activity = nil
        lastState = nil
        Task {
            await activity.end(nil, dismissalPolicy: .immediate)
            print("[LiveAlert] Kết thúc")
        }
    }

    private func retryPendingStart() {
        guard activity == nil, let pendingState else { return }
        self.pendingState = nil
        start(pendingState)
    }

    /// Dọn activity mồ côi còn sót từ lần chạy trước (app bị tắt giữa chừng thì
    /// ActivityKit vẫn giữ nó sống tới 8 tiếng).
    func cleanUpStaleActivities() {
        for activity in Activity<AquaGuardActivityAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
        activity = nil
        lastState = nil
        pendingState = nil
    }

    // MARK: - Helpers

    private func alertConfiguration(
        from old: AquaGuardActivityAttributes.ContentState?,
        to new: AquaGuardActivityAttributes.ContentState
    ) -> AlertConfiguration? {
        if let level = new.flood?.level,
           (old?.flood?.level).map({ level.rank > $0.rank }) ?? (old?.flood == nil) {
            return AlertConfiguration(
                title: "\(new.flood?.headline ?? "")",
                body: "\(new.flood?.sensorName ?? "") — \(new.flood?.percent ?? 0)%",
                sound: .default
            )
        }
        if new.rescue?.stage == .arrived, old?.rescue?.stage != .arrived {
            return AlertConfiguration(
                title: "\(new.rescue?.headline ?? "")",
                body: "\(new.rescue?.rescuerName ?? "")",
                sound: .default
            )
        }
        return nil
    }

    /// `updatedAt` cố tình không tính vào phép so: màn khoá đã tự đếm thời gian
    /// bằng `Text(style: .relative)`, đẩy lại chỉ để đổi chữ "2 phút" là phí
    /// ngân sách cập nhật.
    private func isEquivalent(
        _ lhs: AquaGuardActivityAttributes.ContentState,
        _ rhs: AquaGuardActivityAttributes.ContentState
    ) -> Bool {
        floodEquivalent(lhs.flood, rhs.flood)
            && rescueEquivalent(lhs.rescue, rhs.rescue)
            && lhs.languageCode == rhs.languageCode
    }

    private func floodEquivalent(_ a: FloodSection?, _ b: FloodSection?) -> Bool {
        switch (a, b) {
        case (nil, nil): return true
        case let (x?, y?):
            return x.percent == y.percent && x.level == y.level && x.trend == y.trend
                && x.sensorName == y.sensorName && x.isRinging == y.isRinging
                && x.headline == y.headline
        default: return false
        }
    }

    private func rescueEquivalent(_ a: RescueSection?, _ b: RescueSection?) -> Bool {
        switch (a, b) {
        case (nil, nil): return true
        case let (x?, y?):
            // Khoảng cách so theo bậc 50 m: cứu hộ đi bộ vài bước mà đẩy lại
            // activity thì đốt ngân sách cập nhật cho một thay đổi không ai thấy.
            let bucket: (Double?) -> Int? = { $0.map { Int(($0 / 50).rounded()) } }
            return x.stage == y.stage && x.rescuerName == y.rescuerName
                && bucket(x.distanceMeters) == bucket(y.distanceMeters)
                && x.headline == y.headline
        default: return false
        }
    }
}
