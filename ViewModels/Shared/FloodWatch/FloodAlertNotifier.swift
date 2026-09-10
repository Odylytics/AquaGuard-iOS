//
//  FloodAlertNotifier.swift
//  AquaGuard
//
//  Thông báo cục bộ cho cảnh báo lũ — phần NHÌN THẤY của báo động.
//
//  Còi hú (AlarmAudioPlayer) lo phần nghe; cái này lo phần người dùng cầm máy
//  lên và hiểu chuyện gì đang xảy ra: một banner trên màn hình khoá, có tên
//  điểm đo và mức nước, thay vì chỉ một tiếng hú không rõ từ đâu.
//
//  Đây là local notification, không phải push: app tự bắn cho chính nó khi
//  vòng poll phát hiện nước dâng. Nghĩa là nó chỉ chạy khi app còn sống —
//  cùng giới hạn với còi.
//

import Foundation
import UIKit
@preconcurrency import UserNotifications

@MainActor
final class FloodAlertNotifier {

    static let shared = FloodAlertNotifier()

    /// Một luồng cảnh báo riêng, để gom nhóm trên màn khoá và để có thể gỡ
    /// sạch khi nước rút mà không đụng tới thông báo khác của app.
    private nonisolated static let threadIdentifier = "aquaguard.flood.alarm"
    private nonisolated static let categoryIdentifier = "AQUAGUARD_FLOOD_ALERT"

    private var didRequestAuthorization = false

    private init() {}

    // MARK: - Quyền

    /// Xin quyền thông báo. Gọi lúc vào app với vai người dân; im lặng bỏ qua
    /// nếu người dùng đã từ chối — còi vẫn hú được, chỉ là không có banner.
    func requestAuthorizationIfNeeded() async {
        guard !didRequestAuthorization else { return }
        didRequestAuthorization = true
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
            print("[FloodAlert] Quyền thông báo: \(granted ? "được cấp" : "bị từ chối")")
        } catch {
            print("[FloodAlert] Xin quyền thất bại: \(error.localizedDescription)")
        }
    }

    // MARK: - Bắn thông báo

    /// Báo nước đã vượt ngưỡng. `sensorName` và `percent` lấy từ điểm đo đáng
    /// lo nhất để banner nói được điều cụ thể, không chỉ "có cảnh báo".
    func fireAlarm(sensorName: String, percent: Int?, status: FloodStatus) {
        let content = UNMutableNotificationContent()
        content.title = "Flood alarm title".localized
        if let percent {
            content.body = String(
                format: "Flood alarm body".localized, sensorName, percent
            )
        } else {
            content.body = String(format: "Flood alarm body no percent".localized, sensorName)
        }
        // Bản CẮT NGẮN, không phải file còi hú — xem ghi chú ở
        // `AlarmAudioPlayer.notificationSoundFile` về giới hạn 30 giây của iOS.
        content.sound = UNNotificationSound(
            named: UNNotificationSoundName(AlarmAudioPlayer.notificationSoundFile)
        )
        content.threadIdentifier = Self.threadIdentifier
        content.categoryIdentifier = Self.categoryIdentifier
        content.userInfo = ["status": status.rawValue]
        // `.critical` cần entitlement Apple phải duyệt riêng; `.timeSensitive`
        // thì chỉ cần capability trong Xcode. Không có cái nào thì rơi về mức
        // thường — banner vẫn hiện, và tiếng thật đã do còi lo rồi.
        content.interruptionLevel = .timeSensitive

        // Bắn ngay, không lặp: còi mới là thứ kêu liên tục, chồng banner mỗi
        // vòng poll chỉ làm ngập trung tâm thông báo.
        let request = UNNotificationRequest(
            identifier: "\(Self.threadIdentifier).\(Int(Date().timeIntervalSince1970))",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                print("[FloodAlert] Bắn thông báo lỗi: \(error.localizedDescription)")
            }
        }
    }

    /// Nước đã rút — dọn banner cũ để màn khoá không còn cảnh báo sai.
    nonisolated func clearDelivered() {
        let thread = Self.threadIdentifier
        UNUserNotificationCenter.current().getDeliveredNotifications { notes in
            let ids = notes
                .filter { $0.request.content.threadIdentifier == thread }
                .map(\.request.identifier)
            guard !ids.isEmpty else { return }
            UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids)
        }
    }

    // MARK: - Rung

    /// Rung cảnh báo. Máy trong túi, màn hình tắt — nhiều khi đây là thứ người
    /// dùng nhận ra trước cả tiếng.
    func vibrate() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.warning)
    }
}
