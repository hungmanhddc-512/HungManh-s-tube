import SwiftUI

enum ColorSchemePreference: String, CaseIterable, Identifiable {
    case dark
    case system
    case light

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dark: return "Tối (Khuyên dùng)"
        case .system: return "Theo hệ thống"
        case .light: return "Sáng"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .dark: return .dark
        case .system: return nil
        case .light: return .light
        }
    }
}

enum SleepTimerEndAction: String, CaseIterable, Identifiable {
    case pauseAndExit
    case pauseOnly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pauseAndExit: return "Dừng phát & tắt ứng dụng"
        case .pauseOnly: return "Chỉ dừng phát video/nhạc"
        }
    }

    var subtitle: String {
        switch self {
        case .pauseAndExit: return "Dừng video, tắt âm thanh nền và tự động đóng ứng dụng."
        case .pauseOnly: return "Tạm dừng phát và giữ nguyên ứng dụng."
        }
    }
}

@MainActor
final class AppSettings: ObservableObject {
    @AppStorage("adBlockEnabled") var adBlockEnabled: Bool = true
    @AppStorage("backgroundAudioEnabled") var backgroundAudioEnabled: Bool = true
    @AppStorage("pipEnabled") var pipEnabled: Bool = true
    @AppStorage("hideShortsEnabled") var hideShortsEnabled: Bool = true
    @AppStorage("sponsorBlockEnabled") var sponsorBlockEnabled: Bool = true
    @AppStorage("sponsorSkipSelfPromo") var sponsorSkipSelfPromo: Bool = true
    @AppStorage("sponsorSkipInteraction") var sponsorSkipInteraction: Bool = true
    @AppStorage("sponsorSkipIntroOutro") var sponsorSkipIntroOutro: Bool = false
    @AppStorage("autoDismissContinueWatching") var autoDismissContinueWatching: Bool = true
    @AppStorage("colorSchemePreferenceRaw") private var colorSchemePreferenceRaw: String = ColorSchemePreference.dark.rawValue
    @AppStorage("sleepTimerEndActionRaw") private var sleepTimerEndActionRaw: String = SleepTimerEndAction.pauseAndExit.rawValue
    @AppStorage("sleepTimerFadeOutAudio") var sleepTimerFadeOutAudio: Bool = true

    @AppStorage("totalBlockedAds") var totalBlockedAds: Int = 0
    @AppStorage("totalSkippedSponsors") var totalSkippedSponsors: Int = 0

    @Published var sessionBlockedAds: Int = 0
    @Published var sessionSkippedSponsors: Int = 0

    var colorSchemePreference: ColorSchemePreference {
        get { ColorSchemePreference(rawValue: colorSchemePreferenceRaw) ?? .dark }
        set {
            colorSchemePreferenceRaw = newValue.rawValue
            objectWillChange.send()
        }
    }

    var sleepTimerEndAction: SleepTimerEndAction {
        get { SleepTimerEndAction(rawValue: sleepTimerEndActionRaw) ?? .pauseAndExit }
        set {
            sleepTimerEndActionRaw = newValue.rawValue
            objectWillChange.send()
        }
    }

    var activeSponsorCategories: [String] {
        var categories = ["sponsor"]
        if sponsorSkipSelfPromo { categories.append("selfpromo") }
        if sponsorSkipInteraction { categories.append("interaction") }
        if sponsorSkipIntroOutro {
            categories.append("intro")
            categories.append("outro")
        }
        return categories
    }

    func recordBlockedAd(count: Int = 1) {
        guard count > 0 else { return }
        sessionBlockedAds += count
        totalBlockedAds += count
    }

    func recordSkippedSponsor(count: Int = 1) {
        guard count > 0 else { return }
        sessionSkippedSponsors += count
        totalSkippedSponsors += count
    }

    func resetStats() {
        sessionBlockedAds = 0
        totalBlockedAds = 0
        sessionSkippedSponsors = 0
        totalSkippedSponsors = 0
    }
}
