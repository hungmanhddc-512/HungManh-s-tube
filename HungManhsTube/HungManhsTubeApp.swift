import SwiftUI

@main
struct HungManhsTubeApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var settings = AppSettings()
    @StateObject private var sleepTimer = SleepTimerManager()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView(sleepTimer: sleepTimer)
                .environmentObject(settings)
                .environment(\.locale, Locale(identifier: "vi_VN"))
                .preferredColorScheme(settings.colorSchemePreference.colorScheme)
                .onAppear {
                    AudioSessionManager.shared.configure(
                        backgroundAudioEnabled: settings.backgroundAudioEnabled || settings.pipEnabled
                    )
                }
                .onChange(of: settings.backgroundAudioEnabled) { _ in
                    AudioSessionManager.shared.configure(
                        backgroundAudioEnabled: settings.backgroundAudioEnabled || settings.pipEnabled
                    )
                }
                .onChange(of: settings.pipEnabled) { _ in
                    AudioSessionManager.shared.configure(
                        backgroundAudioEnabled: settings.backgroundAudioEnabled || settings.pipEnabled
                    )
                }
                .onChange(of: scenePhase) { newPhase in
                    handleScenePhaseChange(newPhase)
                }
        }
    }

    private func handleScenePhaseChange(_ phase: ScenePhase) {
        let needsPlaybackSession = settings.backgroundAudioEnabled || settings.pipEnabled
        switch phase {
        case .active:
            sleepTimer.checkExpirationIfNeeded()
            AudioSessionManager.shared.configure(backgroundAudioEnabled: needsPlaybackSession)
        case .background:
            if needsPlaybackSession {
                AudioSessionManager.shared.activateForBackground()
            }
        case .inactive:
            break
        @unknown default:
            break
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // Larger memory & disk URL cache to speed up repeated thumbnails, scripts and API responses.
        URLCache.shared = URLCache(
            memoryCapacity: 32 * 1024 * 1024,
            diskCapacity: 150 * 1024 * 1024,
            diskPath: "HungManhsTubeCache"
        )
        let defaults = UserDefaults.standard
        let bgEnabled = defaults.object(forKey: "backgroundAudioEnabled") as? Bool ?? true
        let pipEnabled = defaults.object(forKey: "pipEnabled") as? Bool ?? true
        AudioSessionManager.shared.configure(backgroundAudioEnabled: bgEnabled || pipEnabled)
        application.beginReceivingRemoteControlEvents()
        return true
    }

    func applicationWillTerminate(_ application: UIApplication) {
        application.endReceivingRemoteControlEvents()
    }
}
