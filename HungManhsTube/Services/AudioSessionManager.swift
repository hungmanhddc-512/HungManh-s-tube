#if os(iOS)
import AVFoundation
import MediaPlayer
import UIKit

final class AudioSessionManager {
    static let shared = AudioSessionManager()

    private var backgroundAudioEnabled = true
    private var isConfigured = false
    private var isSessionActive = false
    private var isObservingNotifications = false

    // Brief in-memory silent audio player used ONLY during the ~1.5s lock-screen transition
    // so iOS keeps the audio pipeline active while WKWebView hands playback back to background audio.
    private var transitionPlayer: AVAudioPlayer?
    private var transitionStopWorkItem: DispatchWorkItem?
    private lazy var silentWavData: Data = Self.makeSilentWavData(durationSeconds: 1.0)

    private init() {
        setupObservers()
    }

    func configure(backgroundAudioEnabled: Bool) {
        if isConfigured && self.backgroundAudioEnabled == backgroundAudioEnabled && (!backgroundAudioEnabled || isSessionActive) {
            return
        }

        self.backgroundAudioEnabled = backgroundAudioEnabled
        let session = AVAudioSession.sharedInstance()
        do {
            if backgroundAudioEnabled {
                // .playback automatically supports AirPlay and Bluetooth A2DP on iOS.
                try session.setCategory(.playback, mode: .moviePlayback, options: [])
                try session.setActive(true)
                isSessionActive = true
            } else {
                stopTransitionKeepAlive()
                try session.setCategory(.ambient, mode: .default, options: [])
                try session.setActive(false, options: .notifyOthersOnDeactivation)
                isSessionActive = false
            }
            isConfigured = true
        } catch {
            print("[HungManhsTube] Lỗi cấu hình AVAudioSession: \(error.localizedDescription)")
        }
    }

    func activateForBackground() {
        guard backgroundAudioEnabled else { return }
        let session = AVAudioSession.sharedInstance()
        do {
            if !isConfigured {
                try session.setCategory(.playback, mode: .moviePlayback, options: [])
                isConfigured = true
            }
            try session.setActive(true)
            isSessionActive = true
        } catch {
            print("[HungManhsTube] Không thể giữ phiên âm thanh nền: \(error.localizedDescription)")
        }
    }

    /// Starts a tiny silent audio bridge for up to `maxDuration` seconds during screen-lock transition
    /// so iOS does not freeze WebKit's WebContent process during the brief pause gap.
    func startTransitionKeepAlive(maxDuration: TimeInterval = 2.5) {
        guard backgroundAudioEnabled else { return }
        activateForBackground()

        transitionStopWorkItem?.cancel()

        do {
            let player: AVAudioPlayer
            if let existing = transitionPlayer {
                player = existing
            } else {
                player = try AVAudioPlayer(data: silentWavData, fileTypeHint: AVFileType.wav.rawValue)
                player.numberOfLoops = -1
                player.volume = 0.0
                player.prepareToPlay()
                transitionPlayer = player
            }
            if !player.isPlaying {
                player.currentTime = 0
                player.play()
            }
        } catch {
            print("[HungManhsTube] Không thể khởi tạo cầu giữ âm thanh chuyển nền: \(error.localizedDescription)")
        }

        let workItem = DispatchWorkItem { [weak self] in
            self?.stopTransitionKeepAlive()
        }
        transitionStopWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + maxDuration, execute: workItem)
    }

    func stopTransitionKeepAlive() {
        transitionStopWorkItem?.cancel()
        transitionStopWorkItem = nil
        if let player = transitionPlayer, player.isPlaying {
            player.stop()
        }
    }

    func deactivateForSleep() {
        stopTransitionKeepAlive()
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setActive(false, options: .notifyOthersOnDeactivation)
            isSessionActive = false
        } catch {
            print("[HungManhsTube] Lỗi tắt phiên âm thanh khi hẹn giờ kết thúc: \(error.localizedDescription)")
        }
    }

    private func setupObservers() {
        guard !isObservingNotifications else { return }
        isObservingNotifications = true

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAudioInterruption(_:)),
            name: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance()
        )
    }

    @objc private func handleAudioInterruption(_ notification: Notification) {
        guard
            let userInfo = notification.userInfo,
            let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
            let type = AVAudioSession.InterruptionType(rawValue: typeValue)
        else {
            return
        }

        if type == .ended {
            guard
                let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt
            else { return }
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
            if options.contains(.shouldResume) && backgroundAudioEnabled {
                activateForBackground()
                NotificationCenter.default.post(name: .hmTubeShouldResumePlayback, object: nil)
            }
        }
    }

    /// Generates a minimal 8kHz 8-bit mono silent PCM WAV buffer in memory (~8KB).
    private static func makeSilentWavData(durationSeconds: Double) -> Data {
        let sampleRate: UInt32 = 8000
        let numChannels: UInt16 = 1
        let bitsPerSample: UInt16 = 8
        let numSamples = UInt32(Double(sampleRate) * durationSeconds)
        let dataSize = numSamples * UInt32(numChannels) * UInt32(bitsPerSample / 8)
        let byteRate = sampleRate * UInt32(numChannels) * UInt32(bitsPerSample / 8)
        let blockAlign = numChannels * (bitsPerSample / 8)
        let chunkSize = 36 + dataSize

        var data = Data(capacity: Int(44 + dataSize))
        func appendLE<T: FixedWidthInteger>(_ value: T) {
            var le = value.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }

        data.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // "RIFF"
        appendLE(chunkSize)
        data.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // "WAVE"
        data.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // "fmt "
        appendLE(UInt32(16)) // PCM subchunk size
        appendLE(UInt16(1))  // PCM format
        appendLE(numChannels)
        appendLE(sampleRate)
        appendLE(byteRate)
        appendLE(blockAlign)
        appendLE(bitsPerSample)
        data.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // "data"
        appendLE(dataSize)
        // 8-bit unsigned PCM silence is 0x80 (128), zero DC offset / no click.
        data.append(Data(repeating: 0x80, count: Int(dataSize)))
        return data
    }
}

extension Notification.Name {
    static let hmTubeShouldResumePlayback = Notification.Name("hmTubeShouldResumePlayback")
}
#endif
