import AVFoundation
import MediaPlayer
import UIKit

final class AudioSessionManager {
    static let shared = AudioSessionManager()

    private var backgroundAudioEnabled = true
    private var isObservingNotifications = false

    private init() {
        setupObservers()
    }

    func configure(backgroundAudioEnabled: Bool) {
        self.backgroundAudioEnabled = backgroundAudioEnabled
        let session = AVAudioSession.sharedInstance()
        do {
            if backgroundAudioEnabled {
                try session.setCategory(
                    .playback,
                    mode: .moviePlayback,
                    options: [.allowAirPlay, .allowBluetoothA2DP]
                )
                try session.setActive(true)
            } else {
                try session.setCategory(.ambient, mode: .default, options: [])
                try session.setActive(false, options: .notifyOthersOnDeactivation)
            }
        } catch {
            print("[HungManhsTube] Failed to configure AVAudioSession: \(error.localizedDescription)")
        }
    }

    func activateForBackground() {
        guard backgroundAudioEnabled else { return }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .playback,
                mode: .moviePlayback,
                options: [.allowAirPlay, .allowBluetoothA2DP]
            )
            try session.setActive(true)
        } catch {
            print("[HungManhsTube] Failed to keep audio session active in background: \(error.localizedDescription)")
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
