//
//  RescueWatchService.swift
//  AquaGuard
//
//  Theo dõi yêu cầu cứu hộ đang chạy của người dân và đẩy lên màn khoá:
//  đội cứu hộ đang ở đâu, còn cách bao xa, đã tới chưa.
//
//  Vì sao cần thứ này khi đã có `LiveTrackingSheet`: cái sheet chỉ sống khi
//  người dùng đang mở app và đang mở đúng màn hình đó. Người đang chờ cứu hộ
//  giữa vùng ngập thì không cầm điện thoại nhìn bản đồ suốt — họ khoá máy để
//  tiết kiệm pin, thỉnh thoảng liếc một cái. Live Activity đúng là dành cho
//  cảnh đó: liếc một cái là biết cứu hộ còn cách bao xa.
//
//  Ba nguồn dữ liệu, khác nhịp:
//    • VỊ TRÍ đội cứu hộ → đẩy realtime qua WebSocket (`location_update`).
//    • TRẠNG THÁI yêu cầu → poll `/sos/my`, vì backend không đẩy sự kiện đổi
//      trạng thái xuống phòng tracking.
//    • QUÃNG ĐƯỜNG còn lại → MapKit (`MKDirections`, `.automobile`), tính lại
//      khi một trong hai bên đi quá 100 m. Phải là đúng phép tính mà
//      `LiveTrackingSheet` dùng để vẽ bản đồ, nếu không thì bản đồ trong app và
//      thẻ trên màn khoá lại nói hai con số khác nhau.
//
//  App vẫn sống khi khoá máy nhờ vòng câm của `AlarmAudioPlayer` (bật cùng lúc
//  với canh lũ), nên WebSocket không bị treo và phần này chạy được ở nền.
//

import Combine
import CoreLocation
import Foundation
import MapKit
import UIKit

@MainActor
final class RescueWatchService: ObservableObject {

    static let shared = RescueWatchService()

    /// Gần hơn ngần này thì coi như đã tới nơi — khớp `LiveTrackingSheet`, để
    /// bản đồ trong app và thẻ trên màn khoá không nói hai điều khác nhau.
    private static let arrivedRadiusMeters: Double = 30

    /// Trạng thái yêu cầu đổi chậm, và WebSocket đã lo phần vị trí, nên poll
    /// thưa hơn hẳn canh lũ.
    private static let foregroundInterval: TimeInterval = 25
    private static let backgroundInterval: TimeInterval = 45

    // MARK: - State

    @Published private(set) var activeRequest: EmergencyRequest?

    private var timer: Timer?
    private var pollTask: Task<Void, Never>?
    private var isWatching = false
    private var cancellables = Set<AnyCancellable>()
    private weak var locationService: LocationService?
    /// Phòng tracking đang tham gia — để không join lại phòng cũ mỗi nhịp.
    private var joinedRequestId: Int?
    /// Khoảng cách XA NHẤT từng đo trong đợt này — mốc 0 của thanh tiến độ.
    /// Xem ghi chú ở `RescueSection.progress` về lý do không dùng khoảng cách
    /// lúc bắt đầu.
    private var farthestDistanceMeters: Double?

    // MARK: Tuyến đường
    //
    // Phải là ĐÚNG phép tính mà `LiveTrackingSheet` dùng để vẽ bản đồ
    // (MKDirections, .automobile, tính lại khi một trong hai bên đi quá 100 m),
    // nếu không thì bản đồ trong app và thẻ trên màn khoá lại nói hai con số
    // khác nhau — đúng cái lỗi vừa sửa.
    private static let routeRefreshThresholdMeters: Double = 100
    private var routeDistanceMeters: Double?
    private var routeTask: Task<Void, Never>?
    private var lastRoutedRescuerCoord: CLLocationCoordinate2D?
    private var lastRoutedMyCoord: CLLocationCoordinate2D?

    private init() {
        // Vị trí đội cứu hộ đẩy về realtime.
        WebSocketService.shared.$rescuerLocation
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.publishSection() }
            .store(in: &cancellables)

        // Socket rớt rồi nối lại thì phải vào lại phòng, nếu không sẽ im lặng
        // không nhận được vị trí nào nữa mà chẳng có dấu hiệu gì.
        WebSocketService.shared.$isConnected
            .receive(on: DispatchQueue.main)
            .sink { [weak self] connected in
                guard let self, connected else { return }
                self.joinedRequestId = nil
                self.joinTrackingIfNeeded()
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

    func start(locationService: LocationService? = nil) {
        if let locationService { self.locationService = locationService }
        guard !isWatching, TokenManager.shared.isAuthenticated else { return }
        isWatching = true

        let interval = UIApplication.shared.applicationState == .background
            ? Self.backgroundInterval
            : Self.foregroundInterval
        rescheduleTimer(interval: interval)
        poll()
        print("[RescueWatch] Bắt đầu theo dõi yêu cầu cứu hộ")
    }

    func stop() {
        guard isWatching else { return }
        isWatching = false
        timer?.invalidate()
        timer = nil
        pollTask?.cancel()
        pollTask = nil
        activeRequest = nil
        joinedRequestId = nil
        farthestDistanceMeters = nil
        resetRoute()
        LiveAlertActivityManager.shared.setRescue(nil)
        print("[RescueWatch] Dừng theo dõi")
    }

    private func rescheduleTimer(interval: TimeInterval) {
        guard isWatching else { return }
        timer?.invalidate()
        // Gọi qua singleton thay vì bắt `self`: closure của Timer là @Sendable.
        let newTimer = Timer(timeInterval: interval, repeats: true) { _ in
            Task { @MainActor in RescueWatchService.shared.poll() }
        }
        newTimer.tolerance = interval * 0.2
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
    }

    // MARK: - Poll trạng thái

    /// Đọc một nhịp. Lỗi mạng thì giữ nguyên trạng thái cũ — thà hiện thông tin
    /// hơi cũ (và widget tự báo "số liệu đã cũ") còn hơn xoá mất thẻ khiến
    /// người đang chờ cứu hộ tưởng yêu cầu của mình đã bị huỷ.
    func poll() {
        guard isWatching, TokenManager.shared.isAuthenticated else { return }
        guard pollTask == nil else { return }

        pollTask = Task { [weak self] in
            defer { self?.pollTask = nil }
            do {
                let response: APIResponse<[APIRescueRequest]> =
                    try await APIService.shared.getRaw("/sos/my")
                guard let self, !Task.isCancelled else { return }
                self.apply(response.data ?? [])
            } catch {
                print("[RescueWatch] Poll lỗi: \(error.localizedDescription)")
            }
        }
    }

    private func apply(_ requests: [APIRescueRequest]) {
        // Yêu cầu "đang chạy" = đã có người nhận và chưa đóng. Nhiều cái cùng
        // lúc thì lấy cái mới nhất — đó là cái người dùng đang chờ.
        let active = requests
            .filter { $0.sosStatus == .assigned || $0.sosStatus == .inProgress }
            .max { $0.createdDate < $1.createdDate }

        guard let active else {
            if activeRequest != nil {
                activeRequest = nil
                joinedRequestId = nil
                farthestDistanceMeters = nil
                resetRoute()
                LiveAlertActivityManager.shared.setRescue(nil)
                print("[RescueWatch] Không còn yêu cầu nào đang chạy")
            }
            return
        }

        activeRequest = EmergencyRequest(
            id: "\(active.id)",
            userId: "\(active.userId ?? 0)",
            localImage: nil,
            photoURL: nil,
            imageURLs: [],
            latitude: active.latitude ?? 0,
            longitude: active.longitude ?? 0,
            address: active.location ?? "",
            description: active.description ?? "",
            requestType: .quickSOS,
            status: active.sosStatus,
            timestamp: active.createdDate,
            rescuerId: active.assignedTo != nil ? "\(active.assignedTo!)" : nil,
            rescuerLatitude: active.rescuerLatitude,
            rescuerLongitude: active.rescuerLongitude,
            rescuerName: active.assignedName
        )
        joinTrackingIfNeeded()
        publishSection()
    }

    /// Vào phòng tracking để nhận vị trí đội cứu hộ. Không join lại phòng cũ.
    private func joinTrackingIfNeeded() {
        guard let request = activeRequest, let id = Int(request.id) else { return }
        guard joinedRequestId != id else { return }
        // Yêu cầu khác → quãng đường khác, mốc cũ không còn nghĩa gì.
        farthestDistanceMeters = nil
        resetRoute()
        WebSocketService.shared.ensureConnected()
        WebSocketService.shared.joinTracking(requestId: id)
        joinedRequestId = id
    }

    // MARK: - Dựng nội dung cho màn khoá

    private func publishSection() {
        guard isWatching, let request = activeRequest else { return }

        // Vị trí đội cứu hộ, tốt nhất trước: WebSocket realtime > ảnh chụp trong
        // yêu cầu. Vị trí của mình: GPS hiện tại > chỗ đã gửi SOS. (App không có
        // background mode `location` nên khi khoá máy GPS đứng yên — người đang
        // chờ cứu hộ thì cũng đứng yên, nên chỗ gửi SOS là mốc đủ tốt.)
        let rescuerCoord = WebSocketService.shared.rescuerLocation ?? request.rescuerCoordinate
        let myCoord = locationService?.currentLocation ?? request.coordinate

        // Đường chim bay: rẻ, luôn tính được, dùng để quyết định "đã tới nơi"
        // và để lấp chỗ trống trong lúc MapKit chưa trả tuyến về.
        var straightLine: Double?
        if let rescuerCoord {
            straightLine = CLLocation(latitude: myCoord.latitude, longitude: myCoord.longitude)
                .distance(from: CLLocation(latitude: rescuerCoord.latitude,
                                           longitude: rescuerCoord.longitude))
            refreshRouteIfNeeded(rescuer: rescuerCoord, mine: myCoord)
        }

        // Con số hiển thị là QUÃNG ĐƯỜNG LÁI XE khi đã có — khớp bản đồ trong
        // app. Chưa có thì tạm dùng đường chim bay và đánh dấu là ước lượng.
        let distance = routeDistanceMeters ?? straightLine
        let isApproximate = routeDistanceMeters == nil

        // "Đã tới nơi" vẫn xét theo đường chim bay: cứu hộ đứng ngay cạnh bạn
        // nhưng bên kia con phố một chiều thì quãng đường lái xe vẫn có thể vài
        // trăm mét, mà rõ ràng là họ đã tới.
        let stage: RescueStage
        if let straightLine, straightLine <= Self.arrivedRadiusMeters {
            stage = .arrived
        } else if straightLine != nil {
            stage = .onTheWay
        } else {
            stage = .waiting
        }

        // Thanh tiến độ: 0 ở mốc xa nhất từng thấy, 1 khi đã tới nơi.
        var progress: Double?
        if stage == .arrived {
            progress = 1
        } else if let distance {
            let farthest = max(farthestDistanceMeters ?? distance, distance)
            farthestDistanceMeters = farthest
            // Mốc quá gần thì phép chia cho ra những bước nhảy vô nghĩa; dưới
            // ngưỡng này coi như đã ở sát nơi rồi.
            progress = farthest > Self.arrivedRadiusMeters
                ? min(1, max(0, 1 - distance / farthest))
                : 1
        }

        let name = request.rescuerName ?? "Rescuer".localized
        let section = RescueSection(
            stage: stage,
            rescuerName: name,
            // Đã tới nơi rồi thì con số mét không còn nghĩa gì — bỏ đi cho gọn.
            distanceMeters: stage == .arrived ? nil : distance,
            isDistanceApproximate: isApproximate,
            progress: progress,
            headline: Self.headlineKey(for: stage).localized,
            detail: Self.detailKey(for: stage).localized,
            updatedAt: Date()
        )
        LiveAlertActivityManager.shared.setRescue(section)
    }

    // MARK: - Tuyến đường (khớp `LiveTrackingSheet`)

    private func resetRoute() {
        routeTask?.cancel()
        routeTask = nil
        routeDistanceMeters = nil
        lastRoutedRescuerCoord = nil
        lastRoutedMyCoord = nil
    }

    /// Tính lại tuyến chỉ khi một trong hai bên đã đi được một quãng đáng kể.
    /// Không có ngưỡng này thì mỗi gói vị trí qua WebSocket lại gọi MapKit một
    /// lần — Apple bóp cổ MKDirections rất nhanh, và pin cũng không chịu nổi.
    private func refreshRouteIfNeeded(rescuer: CLLocationCoordinate2D,
                                      mine: CLLocationCoordinate2D) {
        if let lastRescuer = lastRoutedRescuerCoord,
           let lastMine = lastRoutedMyCoord,
           routeDistanceMeters != nil {
            let rescuerMoved = CLLocation(latitude: rescuer.latitude, longitude: rescuer.longitude)
                .distance(from: CLLocation(latitude: lastRescuer.latitude,
                                           longitude: lastRescuer.longitude))
            let myMoved = CLLocation(latitude: mine.latitude, longitude: mine.longitude)
                .distance(from: CLLocation(latitude: lastMine.latitude,
                                           longitude: lastMine.longitude))
            guard rescuerMoved > Self.routeRefreshThresholdMeters
                    || myMoved > Self.routeRefreshThresholdMeters else { return }
        }
        guard routeTask == nil else { return }

        lastRoutedRescuerCoord = rescuer
        lastRoutedMyCoord = mine

        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: rescuer))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: mine))
        request.transportType = .automobile

        routeTask = Task { [weak self] in
            defer { self?.routeTask = nil }
            do {
                let response = try await MKDirections(request: request).calculate()
                guard let self, !Task.isCancelled else { return }
                guard let route = response.routes.first else { return }
                self.routeDistanceMeters = route.distance
                // Có số mới thì dựng lại nội dung màn khoá ngay, đừng đợi nhịp
                // poll sau — người đang chờ cứu hộ nhìn con số đó liên tục.
                self.publishSection()
            } catch {
                // Không có tuyến đường bộ (qua sông, đường ngập đã bị chặn…):
                // giữ nguyên đường chim bay kèm dấu "~", còn hơn là không có gì.
                print("[RescueWatch] Không tính được tuyến đường: \(error.localizedDescription)")
            }
        }
    }

    private static func headlineKey(for stage: RescueStage) -> String {
        switch stage {
        case .arrived: return "Rescue stage: arrived"
        case .onTheWay: return "Rescue stage: on the way"
        case .waiting: return "Rescue stage: waiting"
        }
    }

    private static func detailKey(for stage: RescueStage) -> String {
        switch stage {
        case .arrived: return "Rescue detail: arrived"
        case .onTheWay: return "Rescue detail: on the way"
        case .waiting: return "Rescue detail: waiting"
        }
    }
}
