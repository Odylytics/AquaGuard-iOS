//
//  FloodWatchService.swift
//  AquaGuard
//
//  Canh lũ cho NGƯỜI DÂN: đọc cảm biến thật của đội cứu hộ, hú còi khi nước lên.
//
//  Cùng luật với web (`FloodAlertCard.jsx` + `useAlarmSound.js`) để hai client
//  không báo động lệch nhau:
//
//    • Nguồn: GET /api/sensors/public — server đã quy đổi sang 4 trạng thái cho
//      người dân. Backend KHÔNG đẩy WebSocket cho người dân (chỉ đẩy cho chủ
//      thiết bị), nên ở đây phải poll, y như web.
//    • Hú từ SIREN_FLOOR, chỉ im khi tụt dưới (SIREN_FLOOR − CLEAR_MARGIN). Có
//      biên độ trễ vì nước dao động quanh đúng ranh giới thì còi bật tắt liên
//      tục, khó chịu hơn là để nó hú thẳng. Hai hằng số này phải khớp web.
//    • Cờ TRẠNG THÁI chứ không phải sự kiện: nước còn cao thì còi còn kêu, chứ
//      không rú 6 giây rồi thôi.
//
//  Hai kiểu tắt tiếng, khác nhau rõ ràng — giống hệt web:
//    • "Im đợt này" (acknowledge): im tới khi nước rút về an toàn, đợt sau tự
//      hú lại. Đây là nút bấm khi đã nghe thấy và đang xử lý.
//    • "Tắt hẳn" (mute): nhớ vào UserDefaults, im tới khi bật lại bằng tay.
//

import Combine
import CoreLocation
import Foundation
import UIKit

@MainActor
final class FloodWatchService: ObservableObject {

    static let shared = FloodWatchService()

    // MARK: - Ngưỡng (bản sao của web — sửa thì sửa cả hai)

    /// Mực nước bắt đầu hú. Khác `alertThreshold` của từng thiết bị (cái đó
    /// quyết định email/thông báo cho người phụ trách thiết bị).
    ///
    /// ⚠️ Phải khớp `SIREN_FLOOR_PCT` trong web
    /// `frontend/src/components/monitoring/WaterSensorCard.jsx`. Lệch nhau thì
    /// người dùng iOS được báo động muộn hơn (hoặc sớm hơn) người dùng web trên
    /// cùng một cái cảm biến.
    static let sirenFloorPercent = 6
    /// Phải tụt dưới (ngưỡng − ngần này) mới cho im. Khớp `ALARM_CLEAR_MARGIN`.
    static let alarmClearMargin = 1

    private static let foregroundInterval: TimeInterval = 10
    /// Nền thì thưa hơn: pin có hạn, mà nước không dâng trong 10 giây.
    private static let backgroundInterval: TimeInterval = 20

    private static let mutedKey = "aquaguard_flood_alarm_muted"

    // MARK: - State cho UI

    @Published private(set) var sensors: [PublicSensor] = []
    /// Có điểm đo nào đang ở mức đáng báo động không (đã tính biên độ trễ).
    @Published private(set) var isAlarming = false
    /// Còi có đang thực sự kêu không (`isAlarming` trừ đi mute/acknowledge).
    @Published private(set) var isRinging = false
    @Published private(set) var isMuted = UserDefaults.standard.bool(forKey: FloodWatchService.mutedKey)
    @Published private(set) var isAcknowledged = false
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var hasLoaded = false
    /// Điểm đo đáng lo nhất — quyết định tiêu đề và màu của thẻ.
    @Published private(set) var worst: PublicSensor?

    /// Trang chủ hiện thẻ cảnh báo ngập THAY CHO thẻ thời tiết hay không.
    ///
    /// Chỉ một trong hai được hiện. Khi nước còn an toàn (hoặc cảm biến mất
    /// tín hiệu, hoặc chưa tải xong) thì thẻ thời tiết là thứ có ích nhất. Khi
    /// nước đã lên thật thì nó thành thứ yếu — số đo ngoài kia lúc này quan
    /// trọng hơn dự báo, nên thẻ cảnh báo chiếm chỗ.
    var showsFloodCard: Bool {
        hasLoaded && (worst?.status.indicatesWater ?? false)
    }

    // MARK: - Private

    private var timer: Timer?
    private var isWatching = false
    private var pollTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()
    /// Vị trí người dùng, để hiện "cách bạn 800 m". Không bắt buộc.
    private weak var locationService: LocationService?
    /// Mực nước đỉnh của nhịp trước — để suy ra nước đang lên hay đang rút.
    private var previousPeakPercent: Int?
    private var currentTrend: FloodActivityTrend = .rising

    #if DEBUG
    /// Ép báo động để thử: bấm giữ nút loa trên thẻ, khoá màn hình, nghe xem
    /// còi có hú không. Chỉ có trong bản Debug.
    private var selfTestUntil: Date?
    /// Điểm đo giả, chỉ dựng khi lúc thử KHÔNG có cảm biến thật nào online.
    /// Không có nó thì bài thử không kiểm tra được Live Activity — activity cần
    /// một điểm đo có số để hiển thị.
    private var selfTestSensor: PublicSensor?
    #endif

    private init() {
        // Cuộc gọi cứu hộ quan trọng hơn còi: nhường audio session cho WebRTC
        // rồi lấy lại khi cúp máy.
        CallManager.shared.$phase
            .receive(on: DispatchQueue.main)
            .sink { [weak self] phase in
                guard let self, self.isWatching else { return }
                if phase == .idle {
                    AlarmAudioPlayer.shared.reclaimAfterCall()
                } else {
                    AlarmAudioPlayer.shared.yieldToCall()
                }
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)
            .sink { [weak self] _ in self?.rescheduleTimer(interval: Self.backgroundInterval) }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)
            .sink { [weak self] _ in
                self?.rescheduleTimer(interval: Self.foregroundInterval)
                self?.poll()
            }
            .store(in: &cancellables)
    }

    // MARK: - Vòng đời

    /// Bắt đầu canh. Gọi khi người dân đã đăng nhập.
    func start(locationService: LocationService? = nil) {
        if let locationService { self.locationService = locationService }
        guard !isWatching else { return }
        guard TokenManager.shared.isAuthenticated else { return }
        isWatching = true

        // Vòng câm trước, để app không bị treo khi người dùng khoá máy ngay sau
        // khi mở app.
        AlarmAudioPlayer.shared.startKeepAlive()
        Task { await FloodAlertNotifier.shared.requestAuthorizationIfNeeded() }
        // App bị tắt giữa đợt báo động trước thì ActivityKit vẫn giữ activity
        // sống tới 8 tiếng. Dọn trước khi bắt đầu, để không có hai cái chồng
        // nhau và để người dùng không thấy số đo từ hôm qua.
        LiveAlertActivityManager.shared.cleanUpStaleActivities()

        let interval = UIApplication.shared.applicationState == .background
            ? Self.backgroundInterval
            : Self.foregroundInterval
        rescheduleTimer(interval: interval)
        poll()
        print("[FloodWatch] Bắt đầu canh lũ")
    }

    /// Dừng hẳn: đăng xuất, hoặc đổi sang vai không phải người dân.
    func stop() {
        guard isWatching else { return }
        isWatching = false
        timer?.invalidate()
        timer = nil
        pollTask?.cancel()
        pollTask = nil
        AlarmAudioPlayer.shared.stopAll()
        FloodAlertNotifier.shared.clearDelivered()
        // Chỉ gỡ phần của mình. Phần cứu hộ do `RescueWatchService` tự dọn —
        // activity chỉ biến mất khi cả hai phần đều rỗng.
        LiveAlertActivityManager.shared.setFlood(nil)
        isAlarming = false
        isRinging = false
        isAcknowledged = false
        previousPeakPercent = nil
        print("[FloodWatch] Dừng canh lũ")
    }

    private func rescheduleTimer(interval: TimeInterval) {
        guard isWatching else { return }
        timer?.invalidate()
        // Gọi qua singleton thay vì bắt `self`: closure của Timer là @Sendable,
        // bắt một class không Sendable vào đó là lỗi thật ở Swift 6.
        let newTimer = Timer(timeInterval: interval, repeats: true) { _ in
            Task { @MainActor in FloodWatchService.shared.poll() }
        }
        // Cho hệ thống gom timer để đỡ đánh thức CPU liên tục.
        newTimer.tolerance = interval * 0.2
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
    }

    // MARK: - Poll

    /// Đọc một nhịp. Lỗi mạng thì im lặng bỏ qua — nhịp sau thử lại, và quan
    /// trọng hơn: KHÔNG hạ báo động chỉ vì một lần gọi API hỏng.
    func poll() {
        guard isWatching, TokenManager.shared.isAuthenticated else { return }
        guard pollTask == nil else { return }

        pollTask = Task { [weak self] in
            defer { self?.pollTask = nil }
            do {
                let response: APIResponse<[PublicSensor]> =
                    try await APIService.shared.getRaw("/sensors/public")
                guard let self, !Task.isCancelled else { return }
                self.apply(response.data ?? [])
            } catch {
                print("[FloodWatch] Poll lỗi: \(error.localizedDescription)")
            }
        }
    }

    private func apply(_ incoming: [PublicSensor]) {
        var incoming = incoming
        #if DEBUG
        // Đang chạy bài thử mà không có cảm biến thật nào online → ghép điểm đo
        // giả vào để còi, thông báo và Live Activity đều có số mà hiển thị.
        if let fake = selfTestSensor, selfTestUntil != nil {
            incoming.append(fake)
        }
        #endif
        sensors = incoming
        lastUpdated = Date()
        hasLoaded = true
        worst = incoming.max { $0.status.rank < $1.status.rank }
        evaluateAlarm()
    }

    // MARK: - Báo động

    /// Biên độ trễ: đang im thì phải chạm 30% mới hú; đang hú thì phải tụt dưới
    /// 27% mới cho im.
    private func evaluateAlarm() {
        let floor = isAlarming
            ? Self.sirenFloorPercent - Self.alarmClearMargin
            : Self.sirenFloorPercent

        var shouldAlarm = sensors.contains { sensor in
            guard sensor.online, let percent = sensor.percent else { return false }
            return percent >= floor
        }

        #if DEBUG
        if let until = selfTestUntil {
            if Date() < until {
                shouldAlarm = true
            } else {
                // Hết giờ thử: rút điểm đo giả ra để thẻ và màn khoá quay về
                // đúng tình hình thật.
                selfTestUntil = nil
                if selfTestSensor != nil {
                    selfTestSensor = nil
                    sensors.removeAll { $0.id == -1 }
                    worst = sensors.max { $0.status.rank < $1.status.rank }
                }
            }
        }
        #endif

        let wasAlarming = isAlarming
        isAlarming = shouldAlarm

        if shouldAlarm && !wasAlarming {
            onAlarmRaised()
        } else if !shouldAlarm && wasAlarming {
            onAlarmCleared()
        }

        updateRinging()
        updateTrend()
        syncLiveActivity()
    }

    private func onAlarmRaised() {
        let loudest = peakSensor
        FloodAlertNotifier.shared.fireAlarm(
            sensorName: loudest?.name ?? worst?.name ?? "AquaGuard",
            percent: loudest?.percent,
            status: worst?.status ?? .major
        )
        FloodAlertNotifier.shared.vibrate()
        print("[FloodWatch] ⚠️ Vào trạng thái báo động")
    }

    private func onAlarmCleared() {
        // Nước rút thì lên đạn lại: đợt sau vẫn hú dù đợt này người dùng đã bấm
        // im. Đây là điểm khác nhau giữa "im đợt này" và "tắt hẳn".
        isAcknowledged = false
        FloodAlertNotifier.shared.clearDelivered()
        LiveAlertActivityManager.shared.setFlood(nil)
        previousPeakPercent = nil
        print("[FloodWatch] ✅ Hết báo động")
    }

    /// Nối trạng thái báo động với cái loa.
    private func updateRinging() {
        let ringing = isAlarming && !isMuted && !isAcknowledged
        guard ringing != isRinging else { return }
        isRinging = ringing
        if ringing {
            AlarmAudioPlayer.shared.startSiren()
        } else {
            AlarmAudioPlayer.shared.stopSiren()
        }
    }

    // MARK: - Live Activity (màn khoá / Dynamic Island)

    /// Điểm đo có mực nước cao nhất trong số các thiết bị còn sống. Đây là thứ
    /// quyết định con số hiển thị: người dùng cần biết chỗ NẶNG NHẤT, không
    /// phải trung bình.
    private var peakSensor: PublicSensor? {
        sensors
            .filter { $0.online && $0.percent != nil }
            .max { ($0.percent ?? 0) < ($1.percent ?? 0) }
    }

    /// Dựng lại nội dung màn khoá sau mỗi nhịp đo. Manager tự lọc: không đổi gì
    /// thì nó không tiêu ngân sách cập nhật của hệ thống.
    /// Nước đang lên hay đang rút — so với nhịp đo trước. CHỈ gọi từ đường
    /// poll: gọi từ chỗ khác (vd bấm nút loa) sẽ dời mốc so sánh và làm mũi
    /// tên xu hướng luôn hiện "đứng yên".
    private func updateTrend() {
        guard let percent = peakSensor?.percent else { return }
        defer { previousPeakPercent = percent }
        guard let previous = previousPeakPercent else {
            currentTrend = .rising  // vừa vào báo động thì nước vừa lên tới đây
            return
        }
        // 2% mới coi là một hướng đi, dưới đó chỉ là nhiễu của cảm biến.
        if percent - previous >= 2 { currentTrend = .rising }
        else if previous - percent >= 2 { currentTrend = .falling }
        else { currentTrend = .steady }
    }

    private func syncLiveActivity() {
        guard isAlarming, let peak = peakSensor, let percent = peak.percent else { return }

        let status = worst?.status ?? .major
        let section = FloodSection(
            percent: percent,
            level: Self.activityLevel(for: status),
            trend: currentTrend,
            sensorName: peak.name,
            // Widget không có bảng dịch — dịch sẵn ở đây rồi gửi sang.
            headline: status.titleKey.localized,
            advice: status.adviceKey.localized,
            isRinging: isRinging,
            updatedAt: lastUpdated ?? Date()
        )
        LiveAlertActivityManager.shared.setFlood(section)
    }

    /// 4 trạng thái của người dân → 3 mức của widget. `.safe` không bao giờ tới
    /// đây (activity chỉ sống khi đang báo động), `.unknown` thì coi như nặng:
    /// mất tín hiệu giữa lúc nước lên không phải là tin tốt.
    private static func activityLevel(for status: FloodStatus) -> FloodActivityLevel {
        switch status {
        case .danger: return .danger
        case .major, .unknown: return .major
        case .minor, .safe: return .minor
        }
    }

    // MARK: - Nút loa

    /// Một nút, hai nghĩa — theo đúng thứ người dùng đang cần lúc đó:
    ///   đang hú  → im đợt này (nước rút rồi lên lại thì vẫn hú)
    ///   đang im  → bật/tắt hẳn
    func toggleSound() {
        if isRinging {
            isAcknowledged = true
            updateRinging()
            syncLiveActivity()   // màn khoá phải nói được là đang im tiếng
            return
        }
        isMuted.toggle()
        UserDefaults.standard.set(isMuted, forKey: Self.mutedKey)
        if !isMuted { isAcknowledged = false }
        updateRinging()
        syncLiveActivity()
    }

    /// Khoảng cách từ người dùng tới một điểm đo, km. `nil` khi chưa có vị trí.
    func distanceKm(to sensor: PublicSensor) -> Double? {
        guard
            let me = locationService?.currentLocation,
            let lat = sensor.latitude,
            let lng = sensor.longitude
        else { return nil }
        let from = CLLocation(latitude: me.latitude, longitude: me.longitude)
        let to = CLLocation(latitude: lat, longitude: lng)
        return from.distance(from: to) / 1000
    }

    #if DEBUG
    /// Thử toàn bộ đường báo động 60 giây mà không cần nước thật: còi, thông
    /// báo, và Live Activity trên màn khoá. Bấm giữ nút loa trên thẻ, khoá màn
    /// hình, rồi xem/nghe.
    /// 3 phút chứ không phải 1: bấm giữ xong còn phải khoá máy, chờ màn hình
    /// tắt, bấm nút nguồn xem màn khoá, vuốt xem Dynamic Island. 60 giây hết
    /// mất trước khi kịp nhìn.
    func runSelfTest(seconds: TimeInterval = 180) {
        selfTestUntil = Date().addingTimeInterval(seconds)
        isMuted = false
        UserDefaults.standard.set(false, forKey: Self.mutedKey)
        isAcknowledged = false

        // Chỉ dựng điểm đo giả khi không có cảm biến thật nào đang online —
        // có thiết bị thật thì thử trên số thật vẫn hơn.
        let hasLiveSensor = sensors.contains { $0.online && $0.percent != nil }
        if !hasLiveSensor {
            selfTestSensor = PublicSensor(
                id: -1,
                name: "Cảm biến thử nghiệm",
                address: "Self-test",
                status: .major,
                levelKey: "midHigh",
                percent: 62,
                online: true,
                lastSeenAt: ISO8601DateFormatter().string(from: Date())
            )
            if let selfTestSensor { sensors.append(selfTestSensor) }
            worst = sensors.max { $0.status.rank < $1.status.rank }
            lastUpdated = Date()
            hasLoaded = true
        }

        evaluateAlarm()
        print("[FloodWatch] 🧪 Tự kiểm tra báo động trong \(Int(seconds))s")
    }
    #endif
}
