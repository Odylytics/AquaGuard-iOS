//
//  LanguageManager.swift
//  AquaGuard
//
//  Manages the app's language preference (English / Vietnamese).
//

import Combine
import Foundation

enum AppLanguage: String, CaseIterable {
    case english = "en"
    case vietnamese = "vi"

    var displayName: String {
        switch self {
        case .english: return "English"
        case .vietnamese: return "Tiếng Việt"
        }
    }

    var flag: String {
        switch self {
        case .english: return "🇺🇸"
        case .vietnamese: return "🇻🇳"
        }
    }
}

@MainActor
class LanguageManager: ObservableObject {
    static let shared = LanguageManager()

    @Published var current: AppLanguage {
        didSet {
            UserDefaults.standard.set(current.rawValue, forKey: "app_language")
        }
    }

    private init() {
        let saved = UserDefaults.standard.string(forKey: "app_language") ?? "en"
        self.current = AppLanguage(rawValue: saved) ?? .english
    }

    func toggle() {
        current = (current == .english) ? .vietnamese : .english
    }

    // MARK: - Localize

    func localize(_ key: String) -> String {
        AppStrings.translations[key]?[current] ?? key
    }
}

// MARK: - Translations (module-level, no actor isolation)

enum AppStrings {
    static let translations: [String: [AppLanguage: String]] = [
        // MARK: Tab labels
        "Home": [.english: "Home", .vietnamese: "Trang chủ"],
        "Map": [.english: "Map", .vietnamese: "Bản đồ"],
        "Report": [.english: "Report", .vietnamese: "Báo cáo"],
        "Safety": [.english: "Safety", .vietnamese: "An toàn"],
        "Rescue": [.english: "Rescue", .vietnamese: "Cứu hộ"],

        // MARK: HomeView
        "Welcome back,": [.english: "Welcome back,", .vietnamese: "Chào mừng trở lại,"],
        "Sign Out": [.english: "Sign Out", .vietnamese: "Đăng xuất"],
        "Quick Actions": [.english: "Quick Actions", .vietnamese: "Thao tác nhanh"],
        "Shelter": [.english: "Shelter", .vietnamese: "Nơi trú ẩn"],
        "Family": [.english: "Family", .vietnamese: "Gia đình"],
        "Active Alerts": [.english: "Active Alerts", .vietnamese: "Cảnh báo"],
        "Active": [.english: "Active", .vietnamese: "Đang hoạt động"],
        "SOS Sent": [.english: "SOS Sent", .vietnamese: "Đã gửi SOS"],
        "SOS Message": [
            .english: "Your information is sent! Stay at your current position and wait for help",
            .vietnamese: "Thông tin của bạn đã được gửi! Hãy ở nguyên vị trí và chờ cứu hộ",
        ],

        // MARK: StatusCard
        "Safe": [.english: "Safe", .vietnamese: "An toàn"],
        "Caution": [.english: "Caution", .vietnamese: "Cảnh giác"],
        "Danger": [.english: "Danger", .vietnamese: "Nguy hiểm"],
        "Critical": [.english: "Critical", .vietnamese: "Nghiêm trọng"],
        "Current Risk Level": [.english: "Current Risk Level", .vietnamese: "Mức rủi ro hiện tại"],
        "Location:": [.english: "Location:", .vietnamese: "Vị trí:"],
        "Location unavailable": [.english: "Location unavailable", .vietnamese: "Chưa có vị trí"],
        "Updating weather...": [.english: "Updating weather...", .vietnamese: "Đang cập nhật thời tiết..."],
        "Enable location to see your local risk": [
            .english: "Enable location to see your local risk",
            .vietnamese: "Bật vị trí để xem mức rủi ro tại chỗ bạn",
        ],
        "Could not load weather data": [
            .english: "Could not load weather data",
            .vietnamese: "Không tải được dữ liệu thời tiết",
        ],
        "Weather unavailable": [
            .english: "Weather unavailable",
            .vietnamese: "Chưa có dữ liệu thời tiết",
        ],
        "Rain": [.english: "Rain", .vietnamese: "Mưa"],
        "Wind": [.english: "Wind", .vietnamese: "Gió"],
        "Humidity": [.english: "Humidity", .vietnamese: "Độ ẩm"],
        "Humidity unavailable": [
            .english: "—",
            .vietnamese: "—",
        ],
        "Conditions look stable near you": [
            .english: "Conditions look stable near you",
            .vietnamese: "Thời tiết ổn định quanh bạn",
        ],
        "Stay alert for changing weather": [
            .english: "Stay alert for changing weather",
            .vietnamese: "Theo dõi sát diễn biến thời tiết",
        ],
        "Limit travel and prepare for flooding": [
            .english: "Limit travel and prepare for flooding",
            .vietnamese: "Hạn chế di chuyển và chuẩn bị chống ngập",
        ],
        "Take immediate precautions": [
            .english: "Take immediate precautions",
            .vietnamese: "Cần phòng ngừa ngay",
        ],

        // MARK: Dev Mode
        "Dev Mode": [.english: "Dev Mode", .vietnamese: "Chế độ Dev"],
        "Simulate weather status": [
            .english: "Simulate weather status",
            .vietnamese: "Giả lập trạng thái thời tiết",
        ],
        "Real (current location)": [
            .english: "Real (current location)",
            .vietnamese: "Thật (vị trí hiện tại)",
        ],
        "Preview: Safe": [.english: "Preview: Safe", .vietnamese: "Xem thử: An toàn"],
        "Preview: Caution": [.english: "Preview: Caution", .vietnamese: "Xem thử: Cảnh giác"],
        "Preview: Danger": [.english: "Preview: Danger", .vietnamese: "Xem thử: Nguy hiểm"],
        "Preview: Critical": [.english: "Preview: Critical", .vietnamese: "Xem thử: Nghiêm trọng"],
        "Dev mode uses mock location and weather for the Status Card preview.": [
            .english: "Dev mode uses mock location and weather for the Status Card preview.",
            .vietnamese: "Chế độ Dev dùng vị trí và thời tiết giả lập để xem thử thẻ trạng thái.",
        ],

        // MARK: SafetyView
        "Emergency Assistance": [.english: "Emergency Assistance", .vietnamese: "Hỗ trợ khẩn cấp"],
        "Police": [.english: "Police", .vietnamese: "Công an"],
        "Fire Brigade": [.english: "Fire Brigade", .vietnamese: "Cứu hỏa"],
        "Ambulance": [.english: "Ambulance", .vietnamese: "Cấp cứu"],
        "Tap to Register": [.english: "Tap to Register", .vietnamese: "Nhấn để đăng ký"],
        "Select your Carrier": [.english: "Select your Carrier", .vietnamese: "Chọn nhà mạng"],
        "Cancel": [.english: "Cancel", .vietnamese: "Hủy"],
        "Safety Guides": [.english: "Safety Guides", .vietnamese: "Hướng dẫn an toàn"],
        "Before a Flood": [.english: "Before a Flood", .vietnamese: "Trước khi lũ đến"],
        "During a Flood": [.english: "During a Flood", .vietnamese: "Trong lúc lũ lụt"],
        "After a Flood": [.english: "After a Flood", .vietnamese: "Sau lũ lụt"],
        "Health & Hygiene After Flooding": [
            .english: "Health & Hygiene After Flooding", .vietnamese: "Sức khỏe & vệ sinh sau lũ",
        ],
        "Vehicle Safety": [.english: "Vehicle Safety", .vietnamese: "An toàn phương tiện"],
        "Medium": [.english: "Medium", .vietnamese: "Trung bình"],
        "High": [.english: "High", .vietnamese: "Cao"],

        // Safety steps - Before a Flood
        "Prepare an emergency kit with flashlight, batteries, first aid, medications, and at least 3 days of water and food": [
            .english: "Prepare an emergency kit with flashlight, batteries, first aid, medications, and at least 3 days of water and food",
            .vietnamese: "Chuẩn bị túi đồ khẩn cấp gồm đèn pin, pin dự phòng, dụng cụ sơ cứu, thuốc men, và ít nhất 3 ngày nước uống, thức ăn",
        ],
        "Know your evacuation route in advance and agree on a safe meeting point with your family": [
            .english: "Know your evacuation route in advance and agree on a safe meeting point with your family",
            .vietnamese: "Xác định trước lộ trình sơ tán và thống nhất với gia đình một điểm hẹn an toàn",
        ],
        "Keep your phone charged and turn on flood alerts so you're notified the moment your area is at risk": [
            .english: "Keep your phone charged and turn on flood alerts so you're notified the moment your area is at risk",
            .vietnamese: "Luôn sạc đầy điện thoại và bật cảnh báo lũ để được thông báo ngay khi khu vực của bạn có nguy cơ",
        ],
        "Move valuables and important documents to higher shelves or an upper floor before water starts rising": [
            .english: "Move valuables and important documents to higher shelves or an upper floor before water starts rising",
            .vietnamese: "Di chuyển đồ có giá trị và giấy tờ quan trọng lên kệ cao hoặc tầng trên trước khi nước bắt đầu dâng",
        ],

        // Safety steps - During a Flood
        "Move to higher ground or the highest floor of your home right away — floodwater can rise faster than expected, so don't wait until it looks dangerous to act": [
            .english: "Move to higher ground or the highest floor of your home right away — floodwater can rise faster than expected, so don't wait until it looks dangerous to act",
            .vietnamese: "Di chuyển đến vùng cao hoặc tầng cao nhất của nhà ngay lập tức — nước lũ có thể dâng nhanh hơn bạn nghĩ, đừng chờ đến khi tình hình trông nguy hiểm mới hành động",
        ],
        "Avoid walking or driving through flood waters no matter how shallow they look — just 15cm of moving water can knock an adult off their feet, and 60cm can sweep away a car": [
            .english: "Avoid walking or driving through flood waters no matter how shallow they look — just 15cm of moving water can knock an adult off their feet, and 60cm can sweep away a car",
            .vietnamese: "Tránh đi bộ hoặc lái xe qua vùng nước ngập dù trông có vẻ nông — chỉ 15cm nước chảy xiết cũng có thể khiến người lớn ngã, và 60cm có thể cuốn trôi cả ô tô",
        ],
        "Stay away from downed power lines and any standing water near them, since electricity can travel through water and cause electrocution from a distance": [
            .english: "Stay away from downed power lines and any standing water near them, since electricity can travel through water and cause electrocution from a distance",
            .vietnamese: "Tránh xa đường dây điện bị đứt và vùng nước đọng gần đó, vì điện có thể truyền qua nước và gây điện giật dù đứng cách xa",
        ],
        "Keep a battery-powered or hand-crank radio nearby for emergency broadcasts, since cell networks and electricity often fail first during severe flooding": [
            .english: "Keep a battery-powered or hand-crank radio nearby for emergency broadcasts, since cell networks and electricity often fail first during severe flooding",
            .vietnamese: "Chuẩn bị sẵn radio dùng pin hoặc quay tay để theo dõi thông báo khẩn cấp, vì mạng di động và điện thường mất trước tiên khi lũ lớn xảy ra",
        ],

        // Safety steps - After a Flood
        "Return home only after authorities officially confirm it's safe — floodwater can hide structural damage and contamination that isn't visible from outside": [
            .english: "Return home only after authorities officially confirm it's safe — floodwater can hide structural damage and contamination that isn't visible from outside",
            .vietnamese: "Chỉ về nhà sau khi chính quyền chính thức xác nhận an toàn — nước lũ có thể che giấu hư hại kết cấu và ô nhiễm mà mắt thường không thấy được",
        ],
        "Document all damage with clear photos and videos before starting cleanup, since this is essential for insurance claims and relief assistance": [
            .english: "Document all damage with clear photos and videos before starting cleanup, since this is essential for insurance claims and relief assistance",
            .vietnamese: "Chụp ảnh và quay video rõ ràng toàn bộ thiệt hại trước khi dọn dẹp, vì đây là bằng chứng cần thiết để yêu cầu bảo hiểm và hỗ trợ cứu trợ",
        ],
        "Clean and disinfect everything that got wet, including floors and furniture, since floodwater often carries sewage and bacteria that can cause illness": [
            .english: "Clean and disinfect everything that got wet, including floors and furniture, since floodwater often carries sewage and bacteria that can cause illness",
            .vietnamese: "Vệ sinh và khử trùng mọi thứ bị ướt, kể cả sàn nhà và đồ nội thất, vì nước lũ thường mang theo nước thải và vi khuẩn gây bệnh",
        ],
        "Inspect your home for structural damage such as cracked foundations or a sagging roof before staying inside, and leave immediately if you notice any": [
            .english: "Inspect your home for structural damage such as cracked foundations or a sagging roof before staying inside, and leave immediately if you notice any",
            .vietnamese: "Kiểm tra kỹ nhà xem có hư hại kết cấu như nứt móng hay mái nhà võng xuống trước khi ở lại, và rời đi ngay nếu phát hiện dấu hiệu bất thường",
        ],

        // Safety steps - Health & Hygiene After Flooding
        "Only drink boiled or bottled water until authorities confirm the local water supply is safe again": [
            .english: "Only drink boiled or bottled water until authorities confirm the local water supply is safe again",
            .vietnamese: "Chỉ uống nước đã đun sôi hoặc nước đóng chai cho đến khi chính quyền xác nhận nguồn nước sinh hoạt đã an toàn trở lại",
        ],
        "Wash your hands frequently with soap, especially after any contact with floodwater, to avoid infection": [
            .english: "Wash your hands frequently with soap, especially after any contact with floodwater, to avoid infection",
            .vietnamese: "Rửa tay thường xuyên bằng xà phòng, đặc biệt sau khi tiếp xúc với nước lũ, để tránh nhiễm khuẩn",
        ],
        "Watch for signs of waterborne illness such as fever, diarrhea, or skin infections, and see a doctor promptly if they appear": [
            .english: "Watch for signs of waterborne illness such as fever, diarrhea, or skin infections, and see a doctor promptly if they appear",
            .vietnamese: "Chú ý các dấu hiệu bệnh do nguồn nước như sốt, tiêu chảy, hoặc nhiễm trùng da, và đi khám ngay nếu xuất hiện",
        ],
        "Throw away any food that touched floodwater, including canned goods with damaged or bulging seals": [
            .english: "Throw away any food that touched floodwater, including canned goods with damaged or bulging seals",
            .vietnamese: "Bỏ toàn bộ thực phẩm đã tiếp xúc với nước lũ, kể cả đồ hộp có nắp bị móp hoặc phồng",
        ],

        // Safety steps - Vehicle Safety
        "Never drive through flooded roads, even ones you know well — floodwater can hide missing manhole covers, washed-out pavement, and downed power lines": [
            .english: "Never drive through flooded roads, even ones you know well — floodwater can hide missing manhole covers, washed-out pavement, and downed power lines",
            .vietnamese: "Không bao giờ lái xe qua đường ngập, kể cả những đoạn đường quen thuộc — nước lũ có thể che giấu nắp cống bị mất, mặt đường bị cuốn trôi, và dây điện bị đứt",
        ],
        "If water starts rising around your car, turn around immediately and head for higher ground rather than trying to push through": [
            .english: "If water starts rising around your car, turn around immediately and head for higher ground rather than trying to push through",
            .vietnamese: "Nếu nước bắt đầu dâng quanh xe, hãy quay đầu ngay và tìm đến vùng cao thay vì cố đi tiếp",
        ],
        "If your car stalls or starts floating in rising water, get out right away and move to higher ground on foot instead of staying inside": [
            .english: "If your car stalls or starts floating in rising water, get out right away and move to higher ground on foot instead of staying inside",
            .vietnamese: "Nếu xe chết máy hoặc bắt đầu nổi trong nước dâng, hãy ra khỏi xe ngay lập tức và đi bộ đến vùng cao thay vì ở lại trong xe",
        ],

        // MARK: Rescue tab content
        "Resource Availability": [
            .english: "Resource Availability", .vietnamese: "Nguồn lực sẵn có",
        ],
        "Rescue Requests": [.english: "Rescue Requests", .vietnamese: "Yêu cầu cứu hộ"],
        "Pending": [.english: "Pending", .vietnamese: "Chờ xử lý"],
        "In Progress": [.english: "In Progress", .vietnamese: "Đang xử lý"],
        "Completed": [.english: "Completed", .vietnamese: "Hoàn thành"],
        "people": [.english: "people", .vietnamese: "người"],
        "Track": [.english: "Track", .vietnamese: "Theo dõi"],
        "Complete": [.english: "Complete", .vietnamese: "Hoàn tất"],
        "Assign Team": [.english: "Assign Team", .vietnamese: "Phân đội"],
        "Rescue Boats": [.english: "Rescue Boats", .vietnamese: "Thuyền cứu hộ"],
        "Shelters Open": [.english: "Shelters Open", .vietnamese: "Nơi trú ẩn"],
        "Medical Teams": [.english: "Medical Teams", .vietnamese: "Đội y tế"],
        "Active Rescues": [.english: "Active Rescues", .vietnamese: "Đang cứu hộ"],

        // MARK: ReportView
        "Location": [.english: "Location", .vietnamese: "Vị trí"],
        "Enter location or pin on map": [
            .english: "Enter location or pin on map",
            .vietnamese: "Nhập vị trí hoặc ghim trên bản đồ",
        ],
        "Water Level": [.english: "Water Level", .vietnamese: "Mực nước"],
        "Low": [.english: "Low", .vietnamese: "Thấp"],
        "Description": [.english: "Description", .vietnamese: "Mô tả"],
        "Add Photo (Optional)": [
            .english: "Add Photo (Optional)", .vietnamese: "Thêm ảnh (Tùy chọn)",
        ],
        "Tap to upload": [.english: "Tap to upload", .vietnamese: "Nhấn để tải ảnh"],
        "Submit Report": [.english: "Submit Report", .vietnamese: "Gửi báo cáo"],
        "Success": [.english: "Success", .vietnamese: "Thành công"],
        "Your report has been submitted successfully.": [
            .english: "Your report has been submitted successfully.",
            .vietnamese: "Báo cáo của bạn đã được gửi thành công.",
        ],
        "Error": [.english: "Error", .vietnamese: "Lỗi"],
        "Select Photo": [.english: "Select Photo", .vietnamese: "Chọn ảnh"],
        "Camera": [.english: "Camera", .vietnamese: "Máy ảnh"],
        "Photo Library": [.english: "Photo Library", .vietnamese: "Thư viện ảnh"],
        "Done": [.english: "Done", .vietnamese: "Xong"],

        // MARK: LoginView
        "Welcome to AquaGuard": [
            .english: "Welcome to AquaGuard", .vietnamese: "Chào mừng đến AquaGuard",
        ],
        "Sign in to access flood alerts and rescue features": [
            .english: "Sign in to access flood alerts and rescue features",
            .vietnamese: "Đăng nhập để truy cập cảnh báo lũ lụt và cứu hộ",
        ],
        "Sign in with Google": [
            .english: "Sign in with Google", .vietnamese: "Đăng nhập bằng Google",
        ],
        "OK": [.english: "OK", .vietnamese: "OK"],

        // MARK: Admin (mobile blocked)
        "Admin Web Only Title": [
            .english: "Admin — Web Only",
            .vietnamese: "Quản trị — chỉ trên Web",
        ],
        "Admin Web Only Message": [
            .english: "Please sign in with a Citizen or Rescuer account. Admin access is available on the web platform only.",
            .vietnamese: "Vui lòng đăng nhập bằng tài khoản Người dân hoặc Đội cứu hộ. Quản trị viên chỉ dùng trên web.",
        ],

        // MARK: Flood alarm (citizen home) — khớp `floodAlert.*` bên web
        "Area flood alert": [
            .english: "Area flood alert", .vietnamese: "Cảnh báo ngập khu vực",
        ],
        "Readings from rescue team sensors": [
            .english: "Readings from rescue team sensors",
            .vietnamese: "Số đo từ cảm biến của đội cứu hộ",
        ],
        "updated": [.english: "updated", .vietnamese: "cập nhật"],
        "away from you": [.english: "{d} away", .vietnamese: "cách bạn {d}"],
        "never": [.english: "never", .vietnamese: "chưa có"],
        "just now": [.english: "just now", .vietnamese: "vừa xong"],
        "minutes ago": [.english: "min ago", .vietnamese: "phút trước"],
        "hours ago": [.english: "hr ago", .vietnamese: "giờ trước"],
        "days ago": [.english: "d ago", .vietnamese: "ngày trước"],
        "Alarm sound": [.english: "Alarm sound", .vietnamese: "Âm thanh cảnh báo"],
        "Alarm sound is off": [
            .english: "Sound is off — tap to turn the alarm on",
            .vietnamese: "Âm thanh đang tắt — bấm để bật còi cảnh báo",
        ],
        "Alarm silenced this time": [
            .english: "Silenced for now — tap to turn it back on",
            .vietnamese: "Đã tắt tiếng đợt này — bấm để bật lại",
        ],

        "Flood status: safe": [.english: "Safe", .vietnamese: "An toàn"],
        "Flood status: minor": [.english: "Minor flooding", .vietnamese: "Ngập ít"],
        "Flood status: major": [.english: "Major flooding", .vietnamese: "Ngập nhiều"],
        "Flood status: danger": [.english: "Dangerous", .vietnamese: "Nguy hiểm"],
        "Flood status: unknown": [.english: "Unknown", .vietnamese: "Chưa rõ"],

        "Flood advice: safe": [
            .english: "No sign of flooding at the measuring points near you.",
            .vietnamese: "Chưa có dấu hiệu ngập tại các điểm đo gần bạn.",
        ],
        "Flood advice: minor": [
            .english: "Water is starting to rise. Keep watching and move belongings off the floor.",
            .vietnamese: "Nước bắt đầu dâng. Theo dõi thêm và đừng để đồ đạc sát sàn nhà.",
        ],
        "Flood advice: major": [
            .english: "Water is rising fast. Move things up high, cut power to low areas, stay off the roads.",
            .vietnamese: "Nước đang lên cao. Kê đồ lên chỗ cao, ngắt điện khu vực thấp, hạn chế ra đường.",
        ],
        "Flood advice: danger": [
            .english: "Very dangerous. Move to high ground now and request rescue if you need help.",
            .vietnamese: "Rất nguy hiểm. Di chuyển tới chỗ cao ngay, gửi yêu cầu cứu hộ nếu cần trợ giúp.",
        ],
        "Flood advice: unknown": [
            .english: "Sensors are offline — no fresh data to assess the situation.",
            .vietnamese: "Cảm biến đang mất kết nối, chưa có số liệu mới để đánh giá.",
        ],

        // Thông báo đẩy khi nước vượt ngưỡng. `%@` = tên điểm đo, `%d` = phần trăm.
        "Flood alarm title": [
            .english: "⚠️ Flood alarm", .vietnamese: "⚠️ Cảnh báo ngập",
        ],
        "Flood alarm body": [
            .english: "%@ is reading %d%% water level. Move to high ground and stay alert.",
            .vietnamese: "%@ đo được mực nước %d%%. Di chuyển lên chỗ cao và theo dõi tình hình.",
        ],
        // MARK: Rescue live activity (màn khoá)
        "Rescuer": [.english: "Rescuer", .vietnamese: "Đội cứu hộ"],
        "Rescue stage: waiting": [
            .english: "Rescue request accepted",
            .vietnamese: "Đã nhận yêu cầu cứu hộ",
        ],
        "Rescue stage: on the way": [
            .english: "Rescuer on the way",
            .vietnamese: "Cứu hộ đang đến",
        ],
        "Rescue stage: arrived": [
            .english: "Rescuer has arrived",
            .vietnamese: "Cứu hộ đã tới nơi",
        ],
        "Rescue detail: waiting": [
            .english: "Waiting for the team to share their location",
            .vietnamese: "Đang chờ đội cứu hộ chia sẻ vị trí",
        ],
        "Rescue detail: on the way": [
            .english: "Stay somewhere safe nearby and keep your phone close",
            .vietnamese: "Ở chỗ an toàn gần đó và giữ máy bên người",
        ],
        "Rescue detail: arrived": [
            .english: "The team is right next to you",
            .vietnamese: "Đội cứu hộ đang ở ngay gần bạn",
        ],

        "Flood alarm body no percent": [
            .english: "%@ has crossed the flood warning level. Stay alert.",
            .vietnamese: "%@ đã vượt ngưỡng cảnh báo ngập. Hãy theo dõi tình hình.",
        ],

        // MARK: Tabs
        "Emergency": [.english: "Emergency", .vietnamese: "Khẩn cấp"],
        "Profile": [.english: "Profile", .vietnamese: "Hồ sơ"],
        "Requests": [.english: "Requests", .vietnamese: "Yêu cầu"],
        "Missions": [.english: "Missions", .vietnamese: "Nhiệm vụ"],
        "Team": [.english: "Team", .vietnamese: "Đội"],
        "Settings": [.english: "Settings", .vietnamese: "Cài đặt"],

        // MARK: Citizen home
        "AquaGuard user": [.english: "AquaGuard user", .vietnamese: "Người dùng AquaGuard"],
        "Mark all as read": [.english: "Mark all as read", .vietnamese: "Đánh dấu đã đọc tất cả"],
        "Show less": [.english: "Show less", .vietnamese: "Thu gọn"],
        "See more": [.english: "See more", .vietnamese: "Xem thêm"],
        "No notifications yet": [.english: "No notifications yet", .vietnamese: "Chưa có thông báo nào"],
        "You're all caught up": [.english: "You're all caught up", .vietnamese: "Bạn đã xem hết thông báo"],
        "Clear": [.english: "Clear", .vietnamese: "Trời quang"],
        "Partly cloudy": [.english: "Partly cloudy", .vietnamese: "Có mây"],
        "Fog": [.english: "Fog", .vietnamese: "Sương mù"],
        "Drizzle": [.english: "Drizzle", .vietnamese: "Mưa phùn"],
        "Freezing drizzle": [.english: "Freezing drizzle", .vietnamese: "Mưa phùn đóng băng"],
        "Light rain": [.english: "Light rain", .vietnamese: "Mưa nhỏ"],
        "Heavy rain": [.english: "Heavy rain", .vietnamese: "Mưa to"],
        "Freezing rain": [.english: "Freezing rain", .vietnamese: "Mưa đóng băng"],
        "Rain showers": [.english: "Rain showers", .vietnamese: "Mưa rào"],
        "Snow": [.english: "Snow", .vietnamese: "Tuyết rơi"],
        "Snow grains": [.english: "Snow grains", .vietnamese: "Tuyết hạt"],
        "Snow showers": [.english: "Snow showers", .vietnamese: "Tuyết rơi từng đợt"],
        "Thunderstorm": [.english: "Thunderstorm", .vietnamese: "Dông"],
        "Thunderstorm with hail": [.english: "Thunderstorm with hail", .vietnamese: "Dông kèm mưa đá"],

        // MARK: Emergency (citizen SOS)
        "Quick SOS": [.english: "Quick SOS", .vietnamese: "SOS nhanh"],
        "History": [.english: "History", .vietnamese: "Lịch sử"],
        "Your emergency request has been sent successfully.": [
            .english: "Your emergency request has been sent successfully.",
            .vietnamese: "Yêu cầu cứu hộ của bạn đã được gửi.",
        ],
        "You must be signed in to send SOS.": [
            .english: "You must be signed in to send SOS.",
            .vietnamese: "Bạn cần đăng nhập để gửi SOS.",
        ],
        "Resolving address...": [.english: "Finding your address...", .vietnamese: "Đang tìm địa chỉ..."],
        "Getting GPS...": [.english: "Getting GPS...", .vietnamese: "Đang lấy GPS..."],
        "Camera access required": [
            .english: "Camera access required",
            .vietnamese: "Cần cấp quyền dùng máy ảnh",
        ],
        "What's your emergency?": [
            .english: "What's your emergency?",
            .vietnamese: "Bạn đang gặp chuyện gì?",
        ],
        "Loading requests...": [.english: "Loading requests...", .vietnamese: "Đang tải yêu cầu..."],
        "No emergency requests yet": [
            .english: "No emergency requests yet",
            .vietnamese: "Chưa có yêu cầu cứu hộ nào",
        ],
        "Use Quick SOS to get help": [
            .english: "Use Quick SOS to get help",
            .vietnamese: "Dùng SOS nhanh để được trợ giúp",
        ],
        "requests": [.english: "requests", .vietnamese: "yêu cầu"],
        "Resolved": [.english: "Resolved", .vietnamese: "Đã xử lý xong"],
        "Assigned": [.english: "Assigned", .vietnamese: "Đã phân công"],
        "Cancelled": [.english: "Cancelled", .vietnamese: "Đã hủy"],
        "Detailed": [.english: "Detailed", .vietnamese: "Chi tiết"],
        "Tap to track rescuer": [
            .english: "Tap to track rescuer",
            .vietnamese: "Nhấn để theo dõi đội cứu hộ",
        ],
        "Could not load photo": [.english: "Could not load photo", .vietnamese: "Không tải được ảnh"],

        // MARK: Live tracking
        "Live Tracking": [.english: "Live Tracking", .vietnamese: "Theo dõi trực tiếp"],
        "Your Location": [.english: "Your Location", .vietnamese: "Vị trí của bạn"],
        "You": [.english: "You", .vietnamese: "Bạn"],
        "Citizen": [.english: "Citizen", .vietnamese: "Người dân"],
        "Loading route...": [.english: "Loading route...", .vietnamese: "Đang tải lộ trình..."],
        "Rescuer location unavailable": [
            .english: "Rescuer location unavailable",
            .vietnamese: "Chưa có vị trí đội cứu hộ",
        ],
        "Waiting for a rescuer to accept...": [
            .english: "Waiting for a rescuer to accept...",
            .vietnamese: "Đang chờ đội cứu hộ nhận...",
        ],
        "A rescue team has been assigned": [
            .english: "A rescue team has been assigned",
            .vietnamese: "Đã phân công đội cứu hộ cho bạn",
        ],
        "is on the way": [.english: "is on the way", .vietnamese: "đang trên đường đến"],
        "Rescuer is on the way": [.english: "Rescuer is on the way", .vietnamese: "Cứu hộ đang đến"],
        "This request has been resolved": [
            .english: "This request has been resolved",
            .vietnamese: "Yêu cầu này đã được xử lý xong",
        ],
        "This request was cancelled": [
            .english: "This request was cancelled",
            .vietnamese: "Yêu cầu này đã bị hủy",
        ],
        "Arrived": [.english: "Arrived", .vietnamese: "Đã đến nơi"],
        "ETA": [.english: "ETA", .vietnamese: "Đến sau"],
        "min": [.english: "min", .vietnamese: "phút"],
        "Call rescuer": [.english: "Call rescuer", .vietnamese: "Gọi đội cứu hộ"],
        "Call citizen": [.english: "Call citizen", .vietnamese: "Gọi người dân"],
        "Tracking": [.english: "Tracking", .vietnamese: "Đang theo dõi"],
        "On the way to the person in need": [
            .english: "On the way to the person in need",
            .vietnamese: "Đang trên đường đến chỗ người cần cứu",
        ],

        // MARK: Voice call
        "Caller": [.english: "Caller", .vietnamese: "Người gọi"],
        "Calling…": [.english: "Calling…", .vietnamese: "Đang gọi…"],
        "Incoming voice call": [.english: "Incoming voice call", .vietnamese: "Cuộc gọi thoại đến"],
        "Connecting…": [.english: "Connecting…", .vietnamese: "Đang kết nối…"],
        "Answer": [.english: "Answer", .vietnamese: "Nhận"],
        "Decline": [.english: "Decline", .vietnamese: "Từ chối"],
        "Mute": [.english: "Mute", .vietnamese: "Tắt mic"],
        "Unmute": [.english: "Unmute", .vietnamese: "Bật mic"],
        "Speaker": [.english: "Speaker", .vietnamese: "Loa ngoài"],
        "End": [.english: "End", .vietnamese: "Kết thúc"],
        "Call ended": [.english: "Call ended", .vietnamese: "Cuộc gọi đã kết thúc"],
        "Call declined": [.english: "Call declined", .vietnamese: "Cuộc gọi bị từ chối"],
        "Call cancelled": [.english: "Call cancelled", .vietnamese: "Đã hủy cuộc gọi"],
        "Connection failed": [.english: "Connection failed", .vietnamese: "Kết nối thất bại"],
        "The other person is offline": [
            .english: "The other person is offline",
            .vietnamese: "Người nhận hiện không trực tuyến",
        ],
        "You can only call during an active rescue": [
            .english: "You can only call during an active rescue",
            .vietnamese: "Chỉ gọi được khi ca cứu hộ đang diễn ra",
        ],
        "There is no one to call yet": [
            .english: "There is no one to call yet",
            .vietnamese: "Chưa có người để gọi",
        ],
        "Could not connect the call": [
            .english: "Could not connect the call",
            .vietnamese: "Không thể kết nối cuộc gọi",
        ],

        // MARK: Family
        "Family Safety": [.english: "Family Safety", .vietnamese: "An toàn gia đình"],
        "Track your family members' locations in real-time": [
            .english: "Track your family members' locations in real-time",
            .vietnamese: "Theo dõi vị trí người thân theo thời gian thực",
        ],
        "Family Members": [.english: "Family Members", .vietnamese: "Thành viên gia đình"],
        "At Risk": [.english: "At Risk", .vietnamese: "Có nguy cơ"],
        "Total": [.english: "Total", .vietnamese: "Tổng số"],
        "Pending Requests": [.english: "Pending Requests", .vietnamese: "Lời mời đang chờ"],
        "Accept": [.english: "Accept", .vietnamese: "Chấp nhận"],
        "Loading...": [.english: "Loading...", .vietnamese: "Đang tải..."],
        "No family members yet": [.english: "No family members yet", .vietnamese: "Chưa có người thân nào"],
        "Tap + to add family members": [
            .english: "Tap + to add family members",
            .vietnamese: "Nhấn + để thêm người thân",
        ],
        "View on Map": [.english: "View on Map", .vietnamese: "Xem trên bản đồ"],
        "Add Family Member": [.english: "Add Family Member", .vietnamese: "Thêm người thân"],
        "Add Member": [.english: "Add Member", .vietnamese: "Thêm người thân"],
        "Enter their phone number to send a safety connection request": [
            .english: "Enter their phone number to send a safety connection request",
            .vietnamese: "Nhập số điện thoại của họ để gửi lời mời kết nối",
        ],
        "Phone number": [.english: "Phone number", .vietnamese: "Số điện thoại"],
        "Phone number is too short": [
            .english: "Phone number is too short",
            .vietnamese: "Số điện thoại quá ngắn",
        ],
        "No user found": [.english: "No user found", .vietnamese: "Không tìm thấy người dùng"],
        "Send Request": [.english: "Send Request", .vietnamese: "Gửi lời mời"],
        "Request Sent!": [.english: "Request sent!", .vietnamese: "Đã gửi lời mời!"],
        "Your request has been sent. They will appear here once they accept.": [
            .english: "Your request has been sent. They will appear here once they accept.",
            .vietnamese: "Đã gửi lời mời. Người thân sẽ hiện ở đây khi họ chấp nhận.",
        ],
        "Back": [.english: "Back", .vietnamese: "Quay lại"],
        "Close": [.english: "Close", .vietnamese: "Đóng"],
        "In Warning Zone": [.english: "In Warning Zone", .vietnamese: "Trong vùng cảnh báo"],
        "In Danger Zone": [.english: "In Danger Zone", .vietnamese: "Trong vùng nguy hiểm"],
        "Unknown": [.english: "Unknown", .vietnamese: "Chưa rõ"],
        "Not updated yet": [.english: "Not updated yet", .vietnamese: "Chưa cập nhật"],
        "Just now": [.english: "Just now", .vietnamese: "Vừa xong"],

        // MARK: Map
        "Moderate": [.english: "Moderate", .vietnamese: "Trung bình"],
        "Severe": [.english: "Severe", .vietnamese: "Nặng"],
        "Severity": [.english: "Severity", .vietnamese: "Mức độ"],
        "Show Route": [.english: "Show Route", .vietnamese: "Chỉ đường"],
        "Call": [.english: "Call", .vietnamese: "Gọi"],
        "Hide": [.english: "Hide", .vietnamese: "Ẩn"],
        "Clouds": [.english: "Clouds", .vietnamese: "Mây"],
        "Temperature": [.english: "Temperature", .vietnamese: "Nhiệt độ"],
        "Pressure": [.english: "Pressure", .vietnamese: "Áp suất"],
        "Waves": [.english: "Waves", .vietnamese: "Sóng"],

        // MARK: Sign in / register
        "Sign In": [.english: "Sign In", .vietnamese: "Đăng nhập"],
        "OR": [.english: "OR", .vietnamese: "HOẶC"],
        "Create an account": [.english: "Create an account", .vietnamese: "Tạo tài khoản"],
        "Create Account": [.english: "Create Account", .vietnamese: "Tạo tài khoản"],
        "Join AquaGuard to stay safe during floods": [
            .english: "Join AquaGuard to stay safe during floods",
            .vietnamese: "Tham gia AquaGuard để an toàn trong mùa lũ",
        ],
        "Already have an account? Sign in": [
            .english: "Already have an account? Sign in",
            .vietnamese: "Đã có tài khoản? Đăng nhập",
        ],
        "Full Name": [.english: "Full Name", .vietnamese: "Họ và tên"],
        "Enter your full name": [.english: "Enter your full name", .vietnamese: "Nhập họ và tên"],
        "Phone Number": [.english: "Phone Number", .vietnamese: "Số điện thoại"],
        "Enter your phone number": [.english: "Enter your phone number", .vietnamese: "Nhập số điện thoại"],
        "Password": [.english: "Password", .vietnamese: "Mật khẩu"],
        "Enter your password": [.english: "Enter your password", .vietnamese: "Nhập mật khẩu"],
        "At least 6 characters": [.english: "At least 6 characters", .vietnamese: "Ít nhất 6 ký tự"],
        "Confirm Password": [.english: "Confirm Password", .vietnamese: "Xác nhận mật khẩu"],
        "Re-enter password": [.english: "Re-enter password", .vietnamese: "Nhập lại mật khẩu"],
        "Passwords do not match": [.english: "Passwords do not match", .vietnamese: "Mật khẩu không khớp"],
        "Please enter your phone number and password.": [
            .english: "Please enter your phone number and password.",
            .vietnamese: "Vui lòng nhập số điện thoại và mật khẩu.",
        ],
        "Please enter your full name.": [
            .english: "Please enter your full name.",
            .vietnamese: "Vui lòng nhập họ và tên.",
        ],
        "Please enter your phone number.": [
            .english: "Please enter your phone number.",
            .vietnamese: "Vui lòng nhập số điện thoại.",
        ],
        "Password must be at least 6 characters.": [
            .english: "Password must be at least 6 characters.",
            .vietnamese: "Mật khẩu phải có ít nhất 6 ký tự.",
        ],
        "Passwords do not match.": [.english: "Passwords do not match.", .vietnamese: "Mật khẩu không khớp."],

        // MARK: Network errors
        "Can't reach the server. Check your connection and try again.": [
            .english: "Can't reach the server. Check your connection and try again.",
            .vietnamese: "Không kết nối được máy chủ. Hãy kiểm tra mạng rồi thử lại.",
        ],
        "Something went wrong. Please try again.": [
            .english: "Something went wrong. Please try again.",
            .vietnamese: "Đã có lỗi xảy ra. Vui lòng thử lại.",
        ],
        "Please sign in to continue.": [
            .english: "Please sign in to continue.",
            .vietnamese: "Vui lòng đăng nhập để tiếp tục.",
        ],
        "Session expired. Please sign in again.": [
            .english: "Session expired. Please sign in again.",
            .vietnamese: "Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.",
        ],

        // MARK: Settings
        "General": [.english: "General", .vietnamese: "Chung"],
        "Support": [.english: "Support", .vietnamese: "Hỗ trợ"],
        "Saved!": [.english: "Saved!", .vietnamese: "Đã lưu!"],
        "Your profile has been updated successfully.": [
            .english: "Your profile has been updated successfully.",
            .vietnamese: "Hồ sơ của bạn đã được cập nhật.",
        ],
        "Edit Profile": [.english: "Edit Profile", .vietnamese: "Chỉnh sửa hồ sơ"],
        "Personal Information": [.english: "Personal Information", .vietnamese: "Thông tin cá nhân"],
        "Emergency Contact": [.english: "Emergency Contact", .vietnamese: "Liên hệ khẩn cấp"],
        "Save Changes": [.english: "Save Changes", .vietnamese: "Lưu thay đổi"],
        "Gender": [.english: "Gender", .vietnamese: "Giới tính"],
        "Male": [.english: "Male", .vietnamese: "Nam"],
        "Female": [.english: "Female", .vietnamese: "Nữ"],
        "Other": [.english: "Other", .vietnamese: "Khác"],
        "Date of Birth": [.english: "Date of Birth", .vietnamese: "Ngày sinh"],
        "Address": [.english: "Address", .vietnamese: "Địa chỉ"],
        "Enter your address": [.english: "Enter your address", .vietnamese: "Nhập địa chỉ"],
        "Detect": [.english: "Detect", .vietnamese: "Định vị"],
        "Location permission denied": [
            .english: "Location permission denied",
            .vietnamese: "Chưa cấp quyền vị trí",
        ],
        "Unable to resolve address": [
            .english: "Could not find the address",
            .vietnamese: "Không tìm được địa chỉ",
        ],
        "Language": [.english: "Language", .vietnamese: "Ngôn ngữ"],
        "Theme": [.english: "Theme", .vietnamese: "Giao diện"],
        "System": [.english: "System", .vietnamese: "Theo hệ thống"],
        "Light": [.english: "Light", .vietnamese: "Sáng"],
        "Dark": [.english: "Dark", .vietnamese: "Tối"],
        "Notifications": [.english: "Notifications", .vietnamese: "Thông báo"],
        "Location Services": [.english: "Location Services", .vietnamese: "Dịch vụ vị trí"],
        "Help & FAQ": [.english: "Help & FAQ", .vietnamese: "Trợ giúp & câu hỏi thường gặp"],
        "About AquaGuard": [.english: "About AquaGuard", .vietnamese: "Về AquaGuard"],
        "Version": [.english: "Version", .vietnamese: "Phiên bản"],

        // MARK: Rescuer requests & missions
        "Team Missions": [.english: "Team Missions", .vietnamese: "Nhiệm vụ của đội"],
        "No missions assigned yet": [
            .english: "No missions assigned yet",
            .vietnamese: "Chưa có nhiệm vụ nào được giao",
        ],
        "No missions": [.english: "No missions", .vietnamese: "Không có nhiệm vụ nào"],
        "No requests": [.english: "No requests", .vietnamese: "Không có yêu cầu nào"],
        "To Start": [.english: "To Start", .vietnamese: "Chờ bắt đầu"],
        "All": [.english: "All", .vietnamese: "Tất cả"],
        "Urgency: critical": [.english: "Critical", .vietnamese: "Nguy cấp"],
        "Mission Details": [.english: "Mission Details", .vietnamese: "Chi tiết nhiệm vụ"],
        "Request Details": [.english: "Request Details", .vietnamese: "Chi tiết yêu cầu"],
        "Assigned team": [.english: "Assigned team", .vietnamese: "Đội phụ trách"],
        "Assigned to": [.english: "Assigned to", .vietnamese: "Người phụ trách"],
        "No one yet": [.english: "No one yet", .vietnamese: "Chưa có"],
        "Start mission": [.english: "Start mission", .vietnamese: "Bắt đầu nhiệm vụ"],
        "Cancel mission": [.english: "Cancel mission", .vietnamese: "Hủy nhiệm vụ"],
        "Mission accepted ✓": [.english: "Mission accepted ✓", .vietnamese: "Đã nhận nhiệm vụ ✓"],
        "Mission started ✓": [.english: "Mission started ✓", .vietnamese: "Đã bắt đầu nhiệm vụ ✓"],
        "Mission completed ✓": [.english: "Mission completed ✓", .vietnamese: "Đã hoàn thành nhiệm vụ ✓"],
        "Mission completed": [.english: "Mission completed", .vietnamese: "Nhiệm vụ đã hoàn thành"],
        "Mission cancelled": [.english: "Mission cancelled", .vietnamese: "Đã hủy nhiệm vụ"],
        "Photos": [.english: "Photos", .vietnamese: "Hình ảnh"],
        "Sort & Filter": [.english: "Sort & Filter", .vietnamese: "Sắp xếp & Lọc"],
        "Clear filters": [.english: "Clear filters", .vietnamese: "Xóa bộ lọc"],
        "SORT BY": [.english: "SORT BY", .vietnamese: "SẮP XẾP"],
        "AGE GROUP": [.english: "AGE GROUP", .vietnamese: "NHÓM TUỔI"],
        "GENDER": [.english: "GENDER", .vietnamese: "GIỚI TÍNH"],
        "CITY": [.english: "CITY", .vietnamese: "THÀNH PHỐ"],
        "Priority": [.english: "Priority", .vietnamese: "Ưu tiên"],
        "Newest": [.english: "Newest", .vietnamese: "Mới nhất"],
        "Oldest": [.english: "Oldest", .vietnamese: "Cũ nhất"],
        "Age: low to high": [.english: "Age: low to high", .vietnamese: "Tuổi: Thấp–Cao"],
        "Age: high to low": [.english: "Age: high to low", .vietnamese: "Tuổi: Cao–Thấp"],

        // MARK: Rescuer team
        "My Team": [.english: "My Team", .vietnamese: "Đội của tôi"],
        "Directory": [.english: "Directory", .vietnamese: "Danh bạ"],
        "Invites": [.english: "Invites", .vietnamese: "Lời mời"],
        "You don't have a rescue team yet": [
            .english: "You don't have a rescue team yet",
            .vietnamese: "Bạn chưa có đội cứu hộ",
        ],
        "Team name": [.english: "Team name", .vietnamese: "Tên đội cứu hộ"],
        "Description (optional)": [.english: "Description (optional)", .vietnamese: "Mô tả (tùy chọn)"],
        "Create Team": [.english: "Create Team", .vietnamese: "Tạo đội"],
        "Edit Team": [.english: "Edit Team", .vietnamese: "Chỉnh sửa đội"],
        "Save": [.english: "Save", .vietnamese: "Lưu"],
        "Leader": [.english: "Leader", .vietnamese: "Đội trưởng"],
        "Co-leader": [.english: "Co-leader", .vietnamese: "Phó đội"],
        "Member": [.english: "Member", .vietnamese: "Thành viên"],
        "Members": [.english: "Members", .vietnamese: "Thành viên"],
        "members": [.english: "members", .vietnamese: "thành viên"],
        "invites pending": [.english: "invites pending", .vietnamese: "lời mời chờ"],
        "Disband team": [.english: "Disband team", .vietnamese: "Giải tán đội"],
        "Leave team": [.english: "Leave team", .vietnamese: "Rời đội"],
        "Invite": [.english: "Invite", .vietnamese: "Mời"],
        "Sent Invites": [.english: "Sent Invites", .vietnamese: "Lời mời đã gửi"],
        "Awaiting reply": [.english: "Awaiting reply", .vietnamese: "Chờ phản hồi"],
        "Promote": [.english: "Promote", .vietnamese: "Thăng cấp"],
        "Demote": [.english: "Demote", .vietnamese: "Giáng cấp"],
        "Remove from team": [.english: "Remove from team", .vietnamese: "Xóa khỏi đội"],
        "In a team": [.english: "In a team", .vietnamese: "Đã có đội"],
        "Invited": [.english: "Invited", .vietnamese: "Đã mời"],
        "No invites": [.english: "No invites", .vietnamese: "Không có lời mời nào"],
        "Invited by": [.english: "Invited by", .vietnamese: "Người mời"],
        "Team created": [.english: "Team created", .vietnamese: "Đã tạo đội thành công"],
        "Team details updated": [.english: "Team details updated", .vietnamese: "Đã cập nhật thông tin đội"],
        "Invite sent": [.english: "Invite sent", .vietnamese: "Đã gửi lời mời"],
        "Invite accepted": [.english: "Invite accepted", .vietnamese: "Đã chấp nhận lời mời"],
        "Invite declined": [.english: "Invite declined", .vietnamese: "Đã từ chối lời mời"],
        "Member promoted": [.english: "Member promoted", .vietnamese: "Đã thăng cấp"],
        "Member demoted": [.english: "Member demoted", .vietnamese: "Đã giáng cấp"],
        "Member removed": [.english: "Member removed", .vietnamese: "Đã xóa thành viên"],
        "You left the team": [.english: "You left the team", .vietnamese: "Đã rời đội"],
        "Team disbanded": [.english: "Team disbanded", .vietnamese: "Đã giải tán đội"],
    ]
}

// MARK: - String Extension for Localization

extension String {
    /// Returns the localized version of the string using the current language setting.
    var localized: String {
        let saved = UserDefaults.standard.string(forKey: "app_language") ?? "en"
        let lang = AppLanguage(rawValue: saved) ?? .english
        return AppStrings.translations[self]?[lang] ?? self
    }
}
