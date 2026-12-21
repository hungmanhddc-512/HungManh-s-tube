import Combine
import Foundation
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

enum SleepTimerMode: Equatable {
    case off
    case countdown(endDate: Date)
    case endOfVideo
}

@MainActor
final class SleepTimerManager: ObservableObject {
    @Published private(set) var mode: SleepTimerMode = .off
    @Published private(set) var remainingSeconds: Int = 0

    static let presetMinutes: [Int] = [5, 10, 15, 30, 45, 60, 90, 120]

    private var timer: Timer?
    private var didTriggerFadeOut = false
    private weak var webViewStore: YouTubeWebViewStore?
    private weak var settings: AppSettings?

    var isActive: Bool {
        mode != .off
    }

    var isEndOfVideoMode: Bool {
        mode == .endOfVideo
    }

    var compactBadgeText: String? {
        switch mode {
        case .off:
            return nil
        case .endOfVideo:
            return "Hết video"
        case .countdown:
            return Self.formatDuration(remainingSeconds)
        }
    }

    var statusDescription: String {
        switch mode {
        case .off:
            return "Đang tắt"
        case .endOfVideo:
            return "Tắt khi hết video hiện tại"
        case .countdown:
            return "Còn \(Self.formatDuration(remainingSeconds))"
        }
    }

    func bind(webViewStore: YouTubeWebViewStore, settings: AppSettings) {
        self.webViewStore = webViewStore
        self.settings = settings
    }

    func startCountdown(minutes: Int) {
        let clampedMinutes = max(1, min(minutes, 300))
        let duration = TimeInterval(clampedMinutes * 60)
        let targetDate = Date().addingTimeInterval(duration)

        didTriggerFadeOut = false
        mode = .countdown(endDate: targetDate)
        remainingSeconds = Int(duration)
        scheduleTickTimer()

        webViewStore?.showToast("Đã hẹn giờ tắt sau \(clampedMinutes) phút")
    }

    func startEndOfVideo() {
        stopTickTimer()
        didTriggerFadeOut = false
        remainingSeconds = 0
        mode = .endOfVideo
        webViewStore?.showToast("Sẽ tắt khi phát hết video hiện tại")
    }

    func addMinutes(_ minutes: Int) {
        guard case .countdown(let currentEndDate) = mode else {
            startCountdown(minutes: minutes)
            return
        }
        let newEndDate = currentEndDate.addingTimeInterval(TimeInterval(minutes * 60))
        didTriggerFadeOut = false
        mode = .countdown(endDate: newEndDate)
        remainingSeconds = max(1, Int(ceil(newEndDate.timeIntervalSinceNow)))
        scheduleTickTimer()
        webViewStore?.showToast("Đã cộng thêm \(minutes) phút hẹn giờ")
    }

    func cancel(showFeedback: Bool = true) {
        let wasActive = isActive
        stopTickTimer()
        didTriggerFadeOut = false
        mode = .off
        remainingSeconds = 0
        webViewStore?.restoreVolumeAfterFade()

        if showFeedback && wasActive {
            webViewStore?.showToast("Đã hủy hẹn giờ tắt")
        }
    }

    func handleVideoEnded() {
        guard mode == .endOfVideo else { return }
        triggerSleepCompletion()
    }

    func checkExpirationIfNeeded() {
        guard case .countdown(let endDate) = mode else { return }
        if Date() >= endDate {
            triggerSleepCompletion()
        } else {
            remainingSeconds = max(1, Int(ceil(endDate.timeIntervalSinceNow)))
        }
    }

    private func scheduleTickTimer() {
        stopTickTimer()
        let newTimer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleTick()
            }
        }
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
    }

    private func stopTickTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func handleTick() {
        guard case .countdown(let endDate) = mode else {
            stopTickTimer()
            return
        }

        let left = endDate.timeIntervalSinceNow
        if left <= 0 {
            triggerSleepCompletion()
            return
        }

        remainingSeconds = Int(ceil(left))

        if left <= 5.0 && !didTriggerFadeOut && (settings?.sleepTimerFadeOutAudio ?? true) {
            didTriggerFadeOut = true
            let fadeMs = max(500, Int(left * 1000))
            webViewStore?.fadeOutAudio(durationMs: fadeMs)
        }
    }

    private func triggerSleepCompletion() {
        stopTickTimer()
        didTriggerFadeOut = false
        mode = .off
        remainingSeconds = 0

        let action = settings?.sleepTimerEndAction ?? .pauseAndExit

        // 1. Stop video playback, exit PiP, and disable auto-resume in JS immediately.
        webViewStore?.stopPlaybackForSleep()

        // 2. Release iOS AVAudioSession when applicable.
        #if os(iOS)
        AudioSessionManager.shared.deactivateForSleep()
        #endif

        switch action {
        case .pauseOnly:
            webViewStore?.showToast("Đã hết giờ hẹn — đã dừng phát")
        case .pauseAndExit:
            webViewStore?.showToast("Đã hết giờ hẹn — đang tắt ứng dụng...")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                #if os(iOS)
                UIControl().sendAction(#selector(URLSessionTask.suspend), to: UIApplication.shared, for: nil)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    exit(0)
                }
                #elseif os(macOS)
                NSApplication.shared.terminate(nil)
                #endif
            }
        }
    }

    static func formatDuration(_ totalSeconds: Int) -> String {
        let safe = max(0, totalSeconds)
        let hours = safe / 3600
        let minutes = (safe % 3600) / 60
        let seconds = safe % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }
}
