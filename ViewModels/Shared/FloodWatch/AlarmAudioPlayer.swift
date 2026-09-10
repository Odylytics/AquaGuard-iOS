//
//  AlarmAudioPlayer.swift
//  AquaGuard
//
//  Còi hú báo lũ — và cái giữ cho app còn sống để hú được.
//
//  Vì sao phức tạp hơn "phát một file mp3":
//
//  iOS treo (suspend) app khoảng 30 giây sau khi vào nền; timer chết theo, nên
//  app không còn biết nước đang dâng để mà kêu. Ngoại lệ là app đang PHÁT ÂM
//  THANH với background mode `audio` (đã bật sẵn trong Info.plist cho cuộc gọi
//  WebRTC) — nên khi bật canh lũ, ta phát một vòng lặp CÂM. Nó không ai nghe
//  thấy, nhiệm vụ duy nhất là giữ tiến trình sống để vòng poll tiếp tục chạy
//  lúc màn hình đã tắt.
//
//  Category `.playback` còn được một thứ mà tiếng thông báo không có: kêu KỂ CẢ
//  khi máy đang gạt nút Silent. Cảnh báo lũ mà bị nút gạt chặn thì vô nghĩa.
//
//  Giới hạn thành thật: vuốt tắt app khỏi App Switcher, hoặc máy vừa khởi động
//  lại, thì không còn tiến trình nào để hú. Muốn kín chỗ đó phải có APNs push.
//

import AVFoundation
import Foundation
import UIKit

final class AlarmAudioPlayer: NSObject {

    static let shared = AlarmAudioPlayer()

    /// Còi hú: bản đầy đủ, lặp vô hạn. `AVAudioPlayer` không giới hạn độ dài.
    static let soundFileName = "aquaguard_sos"
    static let soundFileExtension = "caf"

    /// Tiếng thông báo: **bản cắt ngắn**, không phải bản trên.
    ///
    /// iOS chặn cứng tiếng thông báo tuỳ chỉnh ở 30 giây — dài hơn thì hệ thống
    /// lặng lẽ phát tiếng MẶC ĐỊNH thay thế, không báo lỗi gì. File gốc dài
    /// 97 giây nên phải kèm một bản 28 giây riêng, cùng âm, cho đường này.
    static let notificationSoundFile = "aquaguard_sos_notify.caf"

    private let session = AVAudioSession.sharedInstance()

    /// Vòng câm giữ app sống trong nền. Không ai nghe thấy.
    private var keepAlivePlayer: AVAudioPlayer?
    /// Còi thật, lặp vô hạn cho tới khi nước rút hoặc người dùng tắt tiếng.
    private var sirenPlayer: AVAudioPlayer?

    private(set) var isKeepAliveRunning = false
    private(set) var isSirenPlaying = false

    /// Đang có cuộc gọi WebRTC → nhường hẳn audio session cho nó. Hai bên cùng
    /// giành `AVAudioSession` thì cuộc gọi mất tiếng, mà cuộc gọi cứu hộ thì
    /// quan trọng hơn còi.
    private(set) var isYieldedToCall = false
    /// Còi đang lẽ ra phải kêu, chỉ là đang nhường chỗ cho cuộc gọi.
    private var sirenPendingAfterCall = false
    /// Hệ thống cắt ngang (cuộc gọi đến, báo thức…) lúc còi đang hú.
    private var wasSireningBeforeInterruption = false

    private override init() {
        super.init()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleInterruption(_:)),
            name: AVAudioSession.interruptionNotification,
            object: session
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMediaServicesReset),
            name: AVAudioSession.mediaServicesWereResetNotification,
            object: session
        )
    }

    // MARK: - Giữ app sống

    /// Bật vòng câm. Gọi khi bắt đầu canh lũ.
    func startKeepAlive() {
        guard !isKeepAliveRunning, !isYieldedToCall else { return }
        do {
            // `.mixWithOthers` để việc canh lũ không cắt nhạc người dùng đang
            // nghe. Lúc còi hú thật thì bỏ cờ này ra (xem `startSiren`).
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            print("[Alarm] Không kích hoạt được audio session: \(error.localizedDescription)")
            return
        }

        if keepAlivePlayer == nil {
            keepAlivePlayer = makeSilentPlayer()
        }
        keepAlivePlayer?.numberOfLoops = -1
        keepAlivePlayer?.volume = 0
        keepAlivePlayer?.play()
        isKeepAliveRunning = true
        print("[Alarm] Keep-alive bật — app tiếp tục poll khi khoá màn hình")
    }

    /// Tắt hẳn: hết canh lũ, hoặc đăng xuất. Trả audio session lại cho hệ thống.
    func stopAll() {
        sirenPendingAfterCall = false
        stopSiren(restoreKeepAlive: false)
        keepAlivePlayer?.stop()
        isKeepAliveRunning = false
        // Đang có cuộc gọi cứu hộ thì session là của WebRTC, không phải của ta —
        // tắt nó ở đây sẽ làm cuộc gọi mất tiếng giữa chừng.
        if !isYieldedToCall {
            try? session.setActive(false, options: [.notifyOthersOnDeactivation])
        }
        print("[Alarm] Đã tắt toàn bộ audio canh lũ")
    }

    // MARK: - Còi

    /// Hú, lặp vô hạn. Gọi lại nhiều lần vô hại.
    func startSiren() {
        guard !isSirenPlaying else { return }
        guard !isYieldedToCall else {
            // Đang gọi cứu hộ — nhớ lại để hú tiếp khi cúp máy.
            sirenPendingAfterCall = true
            return
        }

        do {
            // Bỏ `.mixWithOthers`: còi báo lũ được quyền cắt ngang nhạc/podcast.
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            print("[Alarm] Không đặt được session cho còi: \(error.localizedDescription)")
        }

        if sirenPlayer == nil {
            sirenPlayer = makeSirenPlayer()
        }
        guard let sirenPlayer else {
            print("[Alarm] ❌ Thiếu file \(Self.soundFileName).\(Self.soundFileExtension) trong bundle")
            return
        }
        keepAlivePlayer?.pause()
        sirenPlayer.numberOfLoops = -1
        sirenPlayer.volume = 1
        sirenPlayer.currentTime = 0
        sirenPlayer.play()
        isSirenPlaying = true
        print("[Alarm] 🔊 Còi hú")
    }

    /// Im còi. `restoreKeepAlive` = false khi đang tắt hẳn mọi thứ.
    func stopSiren(restoreKeepAlive: Bool = true) {
        sirenPendingAfterCall = false
        wasSireningBeforeInterruption = false
        guard isSirenPlaying || sirenPlayer?.isPlaying == true else {
            if restoreKeepAlive && isKeepAliveRunning { resumeKeepAlive() }
            return
        }
        sirenPlayer?.stop()
        sirenPlayer?.currentTime = 0
        isSirenPlaying = false
        if restoreKeepAlive && isKeepAliveRunning {
            resumeKeepAlive()
        }
        print("[Alarm] 🔇 Còi im")
    }

    private func resumeKeepAlive() {
        guard !isYieldedToCall else { return }
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
        keepAlivePlayer?.play()
    }

    // MARK: - Nhường chỗ cho cuộc gọi

    /// Cuộc gọi WebRTC bắt đầu: bỏ hết audio của mình.
    func yieldToCall() {
        guard !isYieldedToCall else { return }
        isYieldedToCall = true
        if isSirenPlaying {
            sirenPendingAfterCall = true
            sirenPlayer?.stop()
            isSirenPlaying = false
        }
        keepAlivePlayer?.pause()
        print("[Alarm] Nhường audio session cho cuộc gọi")
    }

    /// Cuộc gọi kết thúc: lấy lại session, hú tiếp nếu lúc nãy đang hú.
    func reclaimAfterCall() {
        guard isYieldedToCall else { return }
        isYieldedToCall = false
        guard isKeepAliveRunning else { return }
        resumeKeepAlive()
        if sirenPendingAfterCall {
            sirenPendingAfterCall = false
            startSiren()
        }
        print("[Alarm] Lấy lại audio session sau cuộc gọi")
    }

    // MARK: - Gián đoạn hệ thống

    @objc private func handleInterruption(_ note: Notification) {
        guard
            let info = note.userInfo,
            let raw = info[AVAudioSessionInterruptionTypeKey] as? UInt,
            let type = AVAudioSession.InterruptionType(rawValue: raw)
        else { return }

        switch type {
        case .began:
            // Cuộc gọi đến của hệ thống, báo thức… — audio của ta bị dừng. Ghi
            // lại là lúc đó đang hú, để lát nữa biết mà hú tiếp.
            wasSireningBeforeInterruption = isSirenPlaying
            isSirenPlaying = false
        case .ended:
            // Gián đoạn xong thì tự bật lại: người dùng không phải mở app ra
            // bấm gì cả, mà nước thì vẫn đang lên.
            guard isKeepAliveRunning, !isYieldedToCall else { return }
            // Không có cờ shouldResume thì vẫn bật lại — đây là báo động, thà
            // hú thừa một lần còn hơn im lúc nước đang lên.
            let shouldResume = (info[AVAudioSessionInterruptionOptionKey] as? UInt)
                .map { AVAudioSession.InterruptionOptions(rawValue: $0).contains(.shouldResume) } ?? true
            guard shouldResume else { return }
            if wasSireningBeforeInterruption {
                wasSireningBeforeInterruption = false
                startSiren()   // isSirenPlaying đã về false ở nhánh .began
            } else {
                resumeKeepAlive()
            }
        @unknown default:
            break
        }
    }

    @objc private func handleMediaServicesReset() {
        // Media daemon chết và sống lại: mọi player thành rác, dựng lại từ đầu.
        let wasSirening = isSirenPlaying
        keepAlivePlayer = nil
        sirenPlayer = nil
        isSirenPlaying = false
        guard isKeepAliveRunning else { return }
        isKeepAliveRunning = false
        startKeepAlive()
        if wasSirening { startSiren() }
    }

    // MARK: - Dựng player

    private func makeSirenPlayer() -> AVAudioPlayer? {
        guard
            let url = Bundle.main.url(
                forResource: Self.soundFileName,
                withExtension: Self.soundFileExtension
            )
        else { return nil }
        let player = try? AVAudioPlayer(contentsOf: url)
        player?.prepareToPlay()
        return player
    }

    /// Vòng câm sinh tại chỗ — không cần thêm file vào bundle cho một thứ
    /// không ai nghe thấy. WAV 16-bit, 8 kHz, mono, nửa giây toàn số 0.
    private func makeSilentPlayer() -> AVAudioPlayer? {
        let player = try? AVAudioPlayer(data: Self.silentWavData())
        player?.prepareToPlay()
        return player
    }

    private static func silentWavData() -> Data {
        let sampleRate: UInt32 = 8000
        let channels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let frames: UInt32 = sampleRate / 2  // 0.5 giây
        let dataBytes = frames * UInt32(channels) * UInt32(bitsPerSample / 8)
        let byteRate = sampleRate * UInt32(channels) * UInt32(bitsPerSample / 8)
        let blockAlign = channels * (bitsPerSample / 8)

        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }

        data.append(contentsOf: Array("RIFF".utf8))
        append(UInt32(36 + dataBytes))
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8))
        append(UInt32(16))           // kích thước khối fmt
        append(UInt16(1))            // PCM
        append(channels)
        append(sampleRate)
        append(byteRate)
        append(blockAlign)
        append(bitsPerSample)
        data.append(contentsOf: Array("data".utf8))
        append(dataBytes)
        data.append(Data(count: Int(dataBytes)))
        return data
    }
}
