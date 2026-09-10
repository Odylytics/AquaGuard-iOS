//
//  WaterSensor.swift
//  AquaGuard
//
//  Cảm biến mực nước, phía NGƯỜI DÂN — đọc từ GET /api/sensors/public.
//
//  Bản sao 1-1 của `publicStatus()` trong backend `config/waterLevels.js`.
//  Server đã quy đổi sẵn 10 mức kỹ thuật (0-9) về 4 trạng thái cho người dân,
//  nên ở đây chỉ cần giải mã chuỗi nó gửi xuống; enum tồn tại để phần còn lại
//  của app không phải so sánh chuỗi thô. Sửa ngưỡng thì sửa ở backend trước.
//

import Foundation
import SwiftUI

// MARK: - Trạng thái ngập (4 mức cho người dân)

enum FloodStatus: String, Codable, CaseIterable {
    case safe
    case minor
    case major
    case danger
    /// Cảm biến mất kết nối — số đo cuối đã cũ, không dùng để trấn an hay doạ.
    case unknown

    /// Thứ tự nặng dần, để chọn thiết bị đáng lo nhất làm tiêu đề thẻ.
    var rank: Int {
        switch self {
        case .danger: return 3
        case .major: return 2
        case .minor: return 1
        case .safe: return 0
        case .unknown: return -1
        }
    }

    /// Có nước thật đang lên hay không.
    ///
    /// `.unknown` KHÔNG tính là có nước: đó là lúc cảm biến mất tín hiệu, và
    /// một thẻ "Chưa rõ" chiếm chỗ thẻ thời tiết thì vừa không nói được gì vừa
    /// lấy mất thông tin đang dùng được.
    var indicatesWater: Bool {
        switch self {
        case .minor, .major, .danger: return true
        case .safe, .unknown: return false
        }
    }

    var color: Color {
        switch self {
        case .danger: return .aquaDanger
        case .major: return Color(red: 0.98, green: 0.45, blue: 0.09)  // #F97316
        case .minor: return .aquaWarning
        case .safe: return .aquaSafe
        case .unknown: return .gray
        }
    }

    var iconName: String {
        switch self {
        case .danger: return "exclamationmark.octagon.fill"
        case .major: return "exclamationmark.triangle.fill"
        case .minor: return "drop.fill"
        case .safe: return "checkmark.shield.fill"
        case .unknown: return "questionmark.circle.fill"
        }
    }

    /// Khoá dịch — khớp với `floodAlert.status.*` bên web.
    var titleKey: String {
        switch self {
        case .danger: return "Flood status: danger"
        case .major: return "Flood status: major"
        case .minor: return "Flood status: minor"
        case .safe: return "Flood status: safe"
        case .unknown: return "Flood status: unknown"
        }
    }

    /// Khoá dịch — khớp với `floodAlert.advice.*` bên web.
    var adviceKey: String {
        switch self {
        case .danger: return "Flood advice: danger"
        case .major: return "Flood advice: major"
        case .minor: return "Flood advice: minor"
        case .safe: return "Flood advice: safe"
        case .unknown: return "Flood advice: unknown"
        }
    }
}

// MARK: - Một điểm đo

/// Một cảm biến như người dân nhìn thấy. Không có phần trăm kỹ thuật của
/// riêng thiết bị, không có bảng hiệu chuẩn — server đã lọc hết.
struct PublicSensor: Decodable, Identifiable, Equatable {
    let id: Int
    let name: String
    let address: String
    let latitude: Double?
    let longitude: Double?
    let status: FloodStatus
    let levelKey: String
    /// `nil` khi thiết bị offline: số đo cuối đã quá cũ để nói về hiện tại.
    let percent: Int?
    let online: Bool
    let lastSeenAt: String?

    private enum CodingKeys: String, CodingKey {
        case id, name, address, latitude, longitude, status, levelKey, percent, online, lastSeenAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        address = try c.decodeIfPresent(String.self, forKey: .address) ?? ""
        latitude = try c.decodeIfPresent(Double.self, forKey: .latitude)
        longitude = try c.decodeIfPresent(Double.self, forKey: .longitude)
        // Backend có thể thêm trạng thái mới; không để nó làm hỏng cả danh sách.
        let rawStatus = try c.decodeIfPresent(String.self, forKey: .status) ?? "unknown"
        status = FloodStatus(rawValue: rawStatus) ?? .unknown
        levelKey = try c.decodeIfPresent(String.self, forKey: .levelKey) ?? "dry"
        percent = try c.decodeIfPresent(Int.self, forKey: .percent)
        online = try c.decodeIfPresent(Bool.self, forKey: .online) ?? false
        lastSeenAt = try c.decodeIfPresent(String.self, forKey: .lastSeenAt)
    }

    /// Dùng cho preview và cho chế độ giả lập báo động khi test.
    init(
        id: Int,
        name: String,
        address: String = "",
        latitude: Double? = nil,
        longitude: Double? = nil,
        status: FloodStatus,
        levelKey: String = "dry",
        percent: Int? = nil,
        online: Bool = true,
        lastSeenAt: String? = nil
    ) {
        self.id = id
        self.name = name
        self.address = address
        self.latitude = latitude
        self.longitude = longitude
        self.status = status
        self.levelKey = levelKey
        self.percent = percent
        self.online = online
        self.lastSeenAt = lastSeenAt
    }

    var lastSeenDate: Date? {
        guard let lastSeenAt else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: lastSeenAt) { return date }
        iso.formatOptions = [.withInternetDateTime]
        return iso.date(from: lastSeenAt)
    }
}
