//
//  AquaGuardLiveActivity.swift
//  CallWidget
//
//  Màn khoá + Dynamic Island cho hai chuyện có thể xảy ra cùng lúc: nước đang
//  dâng, và đội cứu hộ đang trên đường tới.
//
//  MỘT thẻ, không phải hai. `AquaGuardActivityAttributes.ContentState` mang hai
//  phần tuỳ chọn; có phần nào hiện phần đó, có cả hai thì xếp chồng trong cùng
//  một thẻ. Hai thẻ riêng chồng nhau trên màn khoá lúc 2 giờ sáng thì người
//  dùng phải đọc hai lần mới biết chuyện gì.
//
//  Bối cảnh quyết định thiết kế: nửa đêm, còi đang hú hoặc đang ngồi chờ cứu
//  hộ, người dùng vớ điện thoại và nhìn màn hình KHOÁ, chưa đeo kính, có chừng
//  một giây. Nên con số (mực nước, khoảng cách) luôn to nhất khung, và luôn có
//  một hình để nhìn thay vì phải đọc.
//
//  Chỗ dễ sai nhất là SỐ ĐO CŨ: app bị tắt thì thẻ vẫn nằm trên màn khoá với
//  con số cuối cùng. Một cái "12%" đóng băng trong lúc nước đã lên 80%, hay
//  "còn 2 km" trong khi cứu hộ đã bỏ đi, nguy hiểm hơn là không hiện gì. Nên
//  mọi presentation đều kiểm tra `context.isStale` và nói thẳng.
//

import ActivityKit
import SwiftUI
import WidgetKit

// MARK: - Chữ của riêng widget

/// Widget extension là tiến trình riêng, không có `LanguageManager`. Chữ nghiệp
/// vụ (headline, advice, detail) đã được app dịch sẵn và gửi sang; chỉ những
/// nhãn mô tả trạng thái của chính widget mới dịch tại đây.
private enum WidgetText {
    static func floodLabel(_ l: String) -> String { l == "vi" ? "CẢNH BÁO NGẬP" : "FLOOD ALARM" }
    static func rescueLabel(_ l: String) -> String { l == "vi" ? "CỨU HỘ" : "RESCUE" }
    static func muted(_ l: String) -> String { l == "vi" ? "Đã tắt tiếng" : "Sound off" }
    static func awayFromYou(_ l: String) -> String { l == "vi" ? "cách bạn" : "away" }
    static func stale(_ l: String) -> String {
        l == "vi" ? "Số liệu đã cũ — mở AquaGuard để cập nhật"
                  : "Data is stale — open AquaGuard to refresh"
    }
    static func trend(_ t: FloodActivityTrend, _ l: String) -> String {
        switch t {
        case .rising: return l == "vi" ? "đang lên" : "rising"
        case .falling: return l == "vi" ? "đang rút" : "falling"
        case .steady: return l == "vi" ? "chững lại" : "steady"
        }
    }
}

// MARK: - Thanh đo mực nước

/// Nhìn hình nhanh hơn đọc số. Phần đã ngập tô đậm, phần còn lại mờ.
private struct WaterLevelBar: View {
    let ratio: Double
    let color: Color
    var height: CGFloat = 10

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.16))
                Capsule()
                    .fill(LinearGradient(colors: [color.opacity(0.75), color],
                                         startPoint: .leading, endPoint: .trailing))
                    // Luôn chừa một mẩu nhìn thấy được: 2% mà thanh trống trơn
                    // thì người dùng tưởng cảm biến hỏng.
                    .frame(width: max(height, geo.size.width * ratio))
            }
        }
        .frame(height: height)
    }
}

// MARK: - Thanh tiến độ quãng đường cứu hộ

/// Đội cứu hộ đã đi được bao nhiêu phần đường tới chỗ bạn.
///
/// Khác thanh mực nước ở chỗ có một CHẤM chạy: người đang chờ cần thấy có thứ
/// gì đó đang tiến về phía mình, không chỉ là một vệt màu dài ra. Hai đầu là
/// biểu tượng người cứu hộ và vị trí của bạn, để không phải đoán chiều nào là
/// chiều tới.
private struct RescueProgressBar: View {
    let progress: Double
    let color: Color
    var showsEndpoints: Bool = true

    private var clamped: Double { min(1, max(0, progress)) }

    var body: some View {
        HStack(spacing: 6) {
            if showsEndpoints {
                Image(systemName: "figure.wave")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(color.opacity(0.9))
            }

            GeometryReader { geo in
                let knob: CGFloat = 9
                let usable = max(0, geo.size.width - knob)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.16))
                        .frame(height: 6)
                        .frame(maxHeight: .infinity, alignment: .center)

                    Capsule()
                        .fill(LinearGradient(colors: [color.opacity(0.65), color],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: knob / 2 + usable * clamped, height: 6)
                        .frame(maxHeight: .infinity, alignment: .center)

                    Circle()
                        .fill(color)
                        .frame(width: knob, height: knob)
                        .overlay(Circle().stroke(Color.black.opacity(0.35), lineWidth: 1))
                        .offset(x: usable * clamped)
                }
            }
            .frame(height: 10)

            if showsEndpoints {
                Image(systemName: "mappin.circle.fill")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white.opacity(0.45))
            }
        }
    }
}

// MARK: - Widget

struct AquaGuardLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AquaGuardActivityAttributes.self) { context in
            LockScreenView(state: context.state, isStale: context.isStale)
                .activityBackgroundTint(Color.black.opacity(0.92))
                .activitySystemActionForegroundColor(.white)

        } dynamicIsland: { context in
            let s = context.state
            let stale = context.isStale

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    IslandLeading(state: s, isStale: stale)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    IslandTrailing(state: s, isStale: stale)
                }
                DynamicIslandExpandedRegion(.center) {
                    IslandCenter(state: s)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    IslandBottom(state: s, isStale: stale)
                }
            } compactLeading: {
                Image(systemName: s.primaryIcon(isStale: stale))
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(s.primaryColor(isStale: stale))
            } compactTrailing: {
                Text(s.compactValue)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(s.primaryColor(isStale: stale))
            } minimal: {
                Image(systemName: s.primaryIcon(isStale: stale))
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(s.primaryColor(isStale: stale))
            }
            .keylineTint(s.primaryColor(isStale: false))
        }
    }
}

// MARK: - Chọn thứ đại diện khi chỗ hẹp

private extension AquaGuardActivityAttributes.ContentState {
    /// Khi chỉ đủ chỗ cho một biểu tượng/một con số thì NGẬP luôn thắng: nước
    /// dâng là thứ đe doạ tính mạng ngay, còn cứu hộ đang tới là tin tốt.
    func primaryColor(isStale: Bool) -> Color {
        if isStale { return .secondary }
        if let flood { return flood.level.color }
        if let rescue { return rescue.stage.color }
        return .secondary
    }

    func primaryIcon(isStale: Bool) -> String {
        if isStale { return "wifi.exclamationmark" }
        if let flood { return flood.level.iconName }
        if let rescue { return rescue.stage.iconName }
        return "drop.fill"
    }

    /// Con số cho vùng compact của Dynamic Island.
    var compactValue: String {
        if let flood { return "\(flood.percent)%" }
        if let rescue { return rescue.distanceText ?? "—" }
        return "—"
    }
}

// MARK: - Dynamic Island (mở rộng)

private struct IslandLeading: View {
    let state: AquaGuardActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: state.primaryIcon(isStale: isStale))
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(state.primaryColor(isStale: isStale))
            Text(state.flood != nil
                 ? WidgetText.floodLabel(state.languageCode)
                 : WidgetText.rescueLabel(state.languageCode))
                .font(.system(size: 8, weight: .black))
                .foregroundStyle(state.primaryColor(isStale: isStale).opacity(0.9))
        }
        .padding(.leading, 4)
    }
}

private struct IslandTrailing: View {
    let state: AquaGuardActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            if let flood = state.flood {
                Text("\(flood.percent)%")
                    .font(.system(size: 27, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(state.primaryColor(isStale: isStale))
                HStack(spacing: 3) {
                    Image(systemName: flood.trend.iconName)
                    Text(WidgetText.trend(flood.trend, state.languageCode))
                }
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.secondary)
            } else if let rescue = state.rescue {
                Text(rescue.distanceText ?? "—")
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(state.primaryColor(isStale: isStale))
                Text(WidgetText.awayFromYou(state.languageCode))
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.trailing, 4)
    }
}

private struct IslandCenter: View {
    let state: AquaGuardActivityAttributes.ContentState

    var body: some View {
        VStack(spacing: 2) {
            if let flood = state.flood {
                Text(flood.headline)
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundStyle(flood.level.color)
                    .lineLimit(1)
                Text(flood.sensorName)
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else if let rescue = state.rescue {
                Text(rescue.headline)
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundStyle(rescue.stage.color)
                    .lineLimit(1)
                Text(rescue.rescuerName)
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

private struct IslandBottom: View {
    let state: AquaGuardActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        VStack(spacing: 6) {
            if isStale {
                Text(WidgetText.stale(state.languageCode))
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            } else {
                if let flood = state.flood {
                    WaterLevelBar(ratio: flood.fillRatio, color: flood.level.color, height: 7)
                }
                // Có cả hai thì phần dưới nhường chỗ cho CỨU HỘ: phần ngập đã
                // chiếm hết ba vùng trên rồi, còn đây là thông tin chưa nói.
                if let rescue = state.rescue, state.flood != nil {
                    RescueRow(rescue: rescue, lang: state.languageCode, compact: true)
                } else if let flood = state.flood {
                    Text(flood.advice)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity)
                } else if let rescue = state.rescue {
                    if let progress = rescue.progress {
                        RescueProgressBar(progress: progress, color: rescue.stage.color)
                    }
                    Text(rescue.detail)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.top, 2)
    }
}

// MARK: - Màn hình khoá

private struct LockScreenView: View {
    let state: AquaGuardActivityAttributes.ContentState
    let isStale: Bool

    private var lang: String { state.languageCode }
    private var bandColor: Color { state.primaryColor(isStale: isStale) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Vạch màu chạy hết chiều ngang: nhận ra mức độ trước cả khi đọc chữ.
            Rectangle()
                .fill(bandColor)
                .frame(height: 5)

            VStack(alignment: .leading, spacing: 11) {
                if let flood = state.flood {
                    FloodBlock(flood: flood, lang: lang, isStale: isStale)
                }

                // Có cả hai thì kẻ một vạch mảnh: hai chuyện khác nhau, đừng để
                // mắt đọc dính vào nhau thành một câu.
                if state.flood != nil && state.rescue != nil {
                    Rectangle()
                        .fill(Color.white.opacity(0.12))
                        .frame(height: 1)
                }

                if let rescue = state.rescue {
                    RescueRow(rescue: rescue, lang: lang, compact: state.flood != nil)
                }

                if isStale {
                    Label(WidgetText.stale(lang), systemImage: "arrow.trianglehead.2.clockwise")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.orange)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 13)
            .padding(.bottom, 15)
        }
    }
}

/// Khối cảnh báo ngập trên màn khoá.
private struct FloodBlock: View {
    let flood: FloodSection
    let lang: String
    let isStale: Bool

    private var tint: Color { isStale ? .secondary : flood.level.color }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .center, spacing: 13) {
                Image(systemName: isStale ? "wifi.exclamationmark" : flood.level.iconName)
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text(WidgetText.floodLabel(lang))
                        .font(.system(size: 10, weight: .black))
                        .tracking(0.8)
                        .foregroundStyle(tint.opacity(0.95))
                    Text(flood.headline)
                        .font(.system(size: 18, weight: .heavy))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    HStack(spacing: 4) {
                        Image(systemName: "sensor.fill").font(.system(size: 9))
                        Text(flood.sensorName).lineLimit(1)
                    }
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.6))
                }

                Spacer(minLength: 4)

                // Con số to nhất khung — đọc được từ xa, không cần kính.
                VStack(alignment: .trailing, spacing: 1) {
                    Text("\(flood.percent)%")
                        .font(.system(size: 36, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                    HStack(spacing: 3) {
                        Image(systemName: flood.trend.iconName)
                        Text(WidgetText.trend(flood.trend, lang))
                    }
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                }
            }

            WaterLevelBar(ratio: flood.fillRatio, color: tint, height: 10)

            if !isStale {
                HStack(alignment: .top, spacing: 6) {
                    Text(flood.advice)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.white.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                        .lineLimit(2)

                    Spacer(minLength: 4)

                    // Đang báo động mà im tiếng — nói thẳng lý do, không để
                    // người dùng tưởng còi hỏng.
                    if !flood.isRinging {
                        Label(WidgetText.muted(lang), systemImage: "speaker.slash.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.5))
                            .labelStyle(.titleAndIcon)
                            .fixedSize()
                    }
                }
            }
        }
    }
}

/// Hàng cứu hộ. `compact` = đang đứng chung thẻ với cảnh báo ngập, phải nhường
/// chỗ; khi đứng một mình thì được trình bày đầy đủ như khối ngập.
private struct RescueRow: View {
    let rescue: RescueSection
    let lang: String
    var compact: Bool = false

    private var tint: Color { rescue.stage.color }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 6 : 9) {
            infoRow
            if let progress = rescue.progress {
                RescueProgressBar(
                    progress: progress,
                    color: tint,
                    showsEndpoints: !compact
                )
            }
        }
    }

    private var infoRow: some View {
        HStack(alignment: .center, spacing: compact ? 10 : 13) {
            Image(systemName: rescue.stage.iconName)
                .font(.system(size: compact ? 22 : 32, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: compact ? 26 : 36)

            VStack(alignment: .leading, spacing: 2) {
                if !compact {
                    Text(WidgetText.rescueLabel(lang))
                        .font(.system(size: 10, weight: .black))
                        .tracking(0.8)
                        .foregroundStyle(tint.opacity(0.95))
                }
                Text(rescue.headline)
                    .font(.system(size: compact ? 14 : 18, weight: .heavy))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(compact ? rescue.rescuerName : rescue.detail)
                    .font(.system(size: compact ? 10.5 : 12))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if let distance = rescue.distanceText {
                VStack(alignment: .trailing, spacing: 1) {
                    Text(distance)
                        .font(.system(size: compact ? 20 : 30, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                    Text(WidgetText.awayFromYou(lang))
                        .font(.system(size: compact ? 9 : 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
        }
    }
}
