//
//  FloodAlarmCard.swift
//  AquaGuard
//
//  Cảnh báo ngập cho NGƯỜI DÂN trên trang chủ, đọc từ cảm biến thật của đội
//  cứu hộ. Port từ `FloodAlertCard.jsx` bên web.
//
//  Thẻ này trả lời đúng một câu hỏi: "tôi có cần làm gì không?". Nên không có
//  phần trăm, không biểu đồ, không mức 0-9 — chỉ 4 trạng thái kèm việc cần làm.
//  Người dân không vận hành thiết bị; đưa họ con số kỹ thuật chỉ khiến họ phải
//  tự diễn giải.
//

import SwiftUI

struct FloodAlarmCard: View {
    @ObservedObject private var watch = FloodWatchService.shared
    @EnvironmentObject var languageManager: LanguageManager

    /// Số điểm đo hiện trong danh sách. Thẻ trên trang chủ, không phải trang
    /// giám sát — dài quá thì đẩy mọi thứ khác xuống dưới màn hình.
    private let sensorPreviewLimit = 4

    private var status: FloodStatus { watch.worst?.status ?? .unknown }

    /// Việc quyết định CÓ hiện thẻ này hay không nằm ở `HomeView`, dựa trên
    /// `FloodWatchService.showsFloodCard` — thẻ này và thẻ thời tiết thay chỗ
    /// cho nhau, nên chỉ một nơi được cầm quyết định đó.
    var body: some View {
        card
    }

    private var card: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(status.color)
                .frame(height: 6)

            VStack(alignment: .leading, spacing: 14) {
                header
                if watch.isAlarming && !watch.isRinging { silentExplainer }
                sensorList
                footer
            }
            .padding(16)
        }
        .background(status.color.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(status.color.opacity(0.35), lineWidth: 1)
        )
        .animation(.easeInOut(duration: 0.25), value: status)
        .animation(.easeInOut(duration: 0.25), value: watch.isRinging)
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: status.iconName)
                .font(.system(size: 30))
                .foregroundColor(status.color)
                .frame(width: 34)
                // Đang hú thì icon phải động đậy: người dùng liếc qua là biết
                // ngay tiếng đó từ đâu ra.
                .symbolEffect(.pulse, isActive: watch.isRinging)

            VStack(alignment: .leading, spacing: 3) {
                Text(languageManager.localize("Area flood alert"))
                    .font(.caption2)
                    .fontWeight(.bold)
                    .textCase(.uppercase)
                    .foregroundColor(.aquaSubtitle)

                Text(languageManager.localize(status.titleKey))
                    .font(.title2)
                    .fontWeight(.heavy)
                    .foregroundColor(status.color)

                Text(languageManager.localize(status.adviceKey))
                    .font(.subheadline)
                    .foregroundColor(.primary.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            soundButton
        }
    }

    /// Đang hú → bấm để im đợt này. Đang im → bật/tắt hẳn.
    private var soundButton: some View {
        Button(action: { watch.toggleSound() }) {
            Image(systemName: soundIcon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(watch.isRinging ? .white : .aquaSubtitle)
                .frame(width: 38, height: 38)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(watch.isRinging ? Color.aquaDanger : Color.aquaCard)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(watch.isRinging ? Color.aquaDanger : Color.aquaInputBorder, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(languageManager.localize("Alarm sound"))
        #if DEBUG
        // Bấm giữ = thử còi 60 giây mà không cần nước thật. Chỉ bản Debug.
        .onLongPressGesture(minimumDuration: 1.0) {
            watch.runSelfTest()
        }
        #endif
    }

    private var soundIcon: String {
        if watch.isRinging { return "bell.and.waves.left.and.right.fill" }
        return watch.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill"
    }

    // MARK: - Vì sao đang cảnh báo mà không có tiếng

    /// Im lặng không giải thích khiến người dùng tưởng hệ thống hỏng.
    private var silentExplainer: some View {
        Button(action: { watch.toggleSound() }) {
            HStack(spacing: 8) {
                Image(systemName: "speaker.slash.fill")
                    .font(.caption)
                Text(
                    languageManager.localize(
                        watch.isAcknowledged ? "Alarm silenced this time" : "Alarm sound is off"
                    )
                )
                .font(.caption)
                .fontWeight(.semibold)
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .foregroundColor(.aquaWarning)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(Color.aquaWarning.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.aquaWarning.opacity(0.4), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Danh sách điểm đo

    private var sensorList: some View {
        VStack(spacing: 6) {
            ForEach(sortedSensors.prefix(sensorPreviewLimit)) { sensor in
                HStack(spacing: 10) {
                    Image(systemName: sensor.online ? "sensor.fill" : "sensor")
                        .font(.footnote)
                        .foregroundColor(sensor.status.color)
                        .frame(width: 18)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(sensor.name)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .lineLimit(1)
                        Text(subtitle(for: sensor))
                            .font(.caption2)
                            .foregroundColor(.aquaSubtitle)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)

                    Text(languageManager.localize(sensor.status.titleKey))
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundColor(sensor.status.color)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(sensor.status.color.opacity(0.15))
                        .clipShape(Capsule())
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color.aquaCard.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }

    /// Nặng nhất lên đầu — người dùng đọc dòng đầu là đủ.
    private var sortedSensors: [PublicSensor] {
        watch.sensors.sorted { lhs, rhs in
            if lhs.status.rank != rhs.status.rank { return lhs.status.rank > rhs.status.rank }
            return (lhs.percent ?? -1) > (rhs.percent ?? -1)
        }
    }

    private func subtitle(for sensor: PublicSensor) -> String {
        var parts: [String] = []
        if !sensor.address.isEmpty { parts.append(sensor.address) }
        if let km = watch.distanceKm(to: sensor) {
            let distance = km < 1
                ? "\(Int(km * 1000)) m"
                : String(format: "%.1f km", km)
            parts.append(
                languageManager.localize("away from you").replacingOccurrences(of: "{d}", with: distance)
            )
        }
        if parts.isEmpty { parts.append(relativeTime(sensor.lastSeenDate)) }
        return parts.joined(separator: " · ")
    }

    // MARK: - Chân thẻ

    private var footer: some View {
        Text(footerText)
            .font(.caption2)
            .foregroundColor(.aquaSubtitle)
    }

    private var footerText: String {
        let source = languageManager.localize("Readings from rescue team sensors")
        guard let updated = watch.lastUpdated else { return source }
        return "\(source) · \(languageManager.localize("updated")) \(relativeTime(updated))"
    }

    private func relativeTime(_ date: Date?) -> String {
        guard let date else { return languageManager.localize("never") }
        let minutes = Int(Date().timeIntervalSince(date) / 60)
        if minutes < 1 { return languageManager.localize("just now") }
        if minutes < 60 { return "\(minutes) \(languageManager.localize("minutes ago"))" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours) \(languageManager.localize("hours ago"))" }
        return "\(hours / 24) \(languageManager.localize("days ago"))"
    }
}
