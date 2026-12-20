import AVFoundation
import MediaPlayer
import UIKit

final class AudioSessionManager {
    static let shared = AudioSessionManager()

    private var backgroundAudioEnabled = true
    private var isConfigured = false
    private var isSessionActive = false
    private var isObservingNotifications = false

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
                // Note: .playback automatically supports AirPlay and Bluetooth A2DP on iOS.
                // Passing .allowAirPlay / .allowBluetoothA2DP with .playback fails with OSStatus -50.
                try session.setCategory(.playback, mode: .moviePlayback, options: [])
                try session.setActive(true)
                isSessionActive = true
            } else {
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

    func deactivateForSleep() {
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
}

extension Notification.Name {
    static let hmTubeShouldResumePlayback = Notification.Name("hmTubeShouldResumePlayback")
}
