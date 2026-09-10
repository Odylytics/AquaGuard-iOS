//
//  AquaGuardActivityAttributes.swift
//  AquaGuard
//
//  Hình dạng chung của Live Activity trên màn khoá / Dynamic Island.
//
//  ⚠️ Target membership: file này phải thuộc CẢ app target LẪN CallWidget
//  extension target — ActivityKit khớp activity theo tên và cấu trúc kiểu ở
//  hai phía. Giống `CallActivityAttributes`.
//
//  MỘT activity, HAI phần nội dung
//  ────────────────────────────────
//  Người dân có thể đang gặp đồng thời hai chuyện: nước dâng, và đội cứu hộ
//  đang trên đường tới. iOS cho phép chạy nhiều Live Activity một lúc, nhưng
//  hai thẻ chồng nhau trên màn khoá lúc 2 giờ sáng thì lợi bất cập hại — người
//  ta phải đọc hai lần mới biết chuyện gì. Nên ở đây chỉ có MỘT activity, chứa
//  hai phần tuỳ chọn; phần nào có dữ liệu thì hiện, cả hai đều có thì gộp vào
//  cùng một thẻ, cả hai đều rỗng thì activity kết thúc.
//
//  Vì sao chữ nghiệp vụ được dịch sẵn ở phía app: widget extension là tiến
//  trình riêng, không có `LanguageManager`. Kéo cả bảng dịch sang chỉ vì mấy
//  cái nhãn là không đáng, nên app tính sẵn chuỗi rồi gửi qua. Riêng chữ mô tả
//  trạng thái của chính widget (số liệu đã cũ, đã tắt tiếng...) thì app không
//  biết trước lúc nào cần, nên widget tự dịch bằng `languageCode`.
//

import ActivityKit
import Foundation
import SwiftUI

// MARK: - Phần 1: Cảnh báo ngập

enum FloodActivityLevel: String, Codable, Hashable {
    case minor
    case major
    case danger

    var color: Color {
        switch self {
        case .danger: return Color(red: 0.94, green: 0.27, blue: 0.27)  // #EF4444
        case .major: return Color(red: 0.98, green: 0.45, blue: 0.09)   // #F97316
        case .minor: return Color(red: 0.96, green: 0.62, blue: 0.04)   // #F59E0B
        }
    }

    var iconName: String {
        switch self {
        case .danger: return "exclamationmark.octagon.fill"
        case .major: return "exclamationmark.triangle.fill"
        case .minor: return "drop.fill"
        }
    }

    /// Nặng dần — dùng khi phải chọn một màu/biểu tượng đại diện cho cả thẻ.
    var rank: Int {
        switch self {
        case .minor: return 1
        case .major: return 2
        case .danger: return 3
        }
    }
}

enum FloodActivityTrend: String, Codable, Hashable {
    case rising
    case falling
    case steady

    var iconName: String {
        switch self {
        case .rising: return "arrow.up.right"
        case .falling: return "arrow.down.right"
        case .steady: return "arrow.right"
        }
    }
}

struct FloodSection: Codable, Hashable {
    /// Mực nước của điểm đo đáng lo nhất, %.
    var percent: Int
    var level: FloodActivityLevel
    var trend: FloodActivityTrend
    /// Tên điểm đo đang dẫn đầu mức nước.
    var sensorName: String
    /// Tiêu đề đã dịch sẵn (vd "Ngập nhiều").
    var headline: String
    /// Việc cần làm, đã dịch sẵn.
    var advice: String
    /// Còi có đang hú không — để màn khoá nói được vì sao im.
    var isRinging: Bool
    var updatedAt: Date

    /// Chiều dài cột nước cho thanh đo, kẹp về 0…1.
    var fillRatio: Double { min(1, max(0, Double(percent) / 100)) }
}

// MARK: - Phần 2: Cứu hộ đang tới

enum RescueStage: String, Codable, Hashable {
    /// Đã có người nhận nhưng chưa biết họ ở đâu.
    case waiting
    /// Đang di chuyển tới — đã biết khoảng cách.
    case onTheWay
    /// Đã tới nơi (trong bán kính ~30 m).
    case arrived

    var color: Color {
        switch self {
        case .arrived: return Color(red: 0.13, green: 0.77, blue: 0.37)  // #22C55E
        case .onTheWay: return Color(red: 0.02, green: 0.65, blue: 0.83) // #06A6D4
        case .waiting: return Color(red: 0.58, green: 0.64, blue: 0.72)  // #94A3B8
        }
    }

    var iconName: String {
        switch self {
        case .arrived: return "checkmark.circle.fill"
        case .onTheWay: return "figure.wave"
        case .waiting: return "hourglass"
        }
    }
}

struct RescueSection: Codable, Hashable {
    var stage: RescueStage
    var rescuerName: String
    /// Khoảng cách còn lại, mét. `nil` khi chưa có vị trí đội cứu hộ.
    ///
    /// Đây là QUÃNG ĐƯỜNG LÁI XE do MapKit tính, đúng cùng một phép tính mà bản
    /// đồ theo dõi trong app đang dùng. Trước đây chỗ này dùng đường chim bay
    /// cho rẻ, và kết quả là cùng một chuyến mà bản đồ ghi 13.2 km còn màn khoá
    /// ghi 9.2 km — hai con số cùng nhãn "khoảng cách" mà lệch nhau thì người
    /// dùng mất tin vào cả hai.
    var distanceMeters: Double?
    /// `true` khi phải rơi về đường chim bay (MapKit không tìm được tuyến, hoặc
    /// chưa tính xong). Widget thêm dấu "~" để không hứa một độ chính xác mà
    /// con số này không có.
    var isDistanceApproximate: Bool
    /// Tiến độ quãng đường, 0…1. `nil` khi chưa biết vị trí đội cứu hộ.
    ///
    /// Mốc 0 là khoảng cách XA NHẤT từng đo được trong đợt này, không phải
    /// khoảng cách lúc bắt đầu. Cứu hộ hay phải vòng lại vì đường ngập, và một
    /// thanh tiến độ tụt ngược về sau khiến người đang chờ hoảng hơn là yên
    /// tâm — lấy mốc xa nhất thì thanh chỉ có tiến, không có lùi.
    var progress: Double?
    /// Tiêu đề đã dịch sẵn (vd "Cứu hộ đang đến").
    var headline: String
    /// Dòng phụ đã dịch sẵn.
    var detail: String
    var updatedAt: Date

    /// "820 m" hoặc "1.2 km", kèm "~" khi mới là đường chim bay. Định dạng số
    /// nên không cần dịch.
    var distanceText: String? {
        guard let distanceMeters else { return nil }
        let prefix = isDistanceApproximate ? "~" : ""
        if distanceMeters < 1000 {
            return "\(prefix)\(Int(distanceMeters.rounded())) m"
        }
        return prefix + String(format: "%.1f km", distanceMeters / 1000)
    }
}

// MARK: - Activity

struct AquaGuardActivityAttributes: ActivityAttributes {

    public struct ContentState: Codable, Hashable {
        /// Nước đang lên. `nil` khi không có báo động ngập.
        var flood: FloodSection?
        /// Cứu hộ đang tới. `nil` khi không có yêu cầu nào đang chạy.
        var rescue: RescueSection?
        /// "vi" hoặc "en" — để widget tự dịch phần chữ của riêng nó.
        var languageCode: String

        /// Không còn gì để nói thì activity phải biến mất khỏi màn khoá.
        var isEmpty: Bool { flood == nil && rescue == nil }
    }

    /// Lúc activity này bắt đầu (cố định suốt vòng đời).
    var startedAt: Date
}
