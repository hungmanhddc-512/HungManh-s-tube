import SwiftUI

@main
struct HungManhsTubeApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var settings = AppSettings()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(settings)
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
        AudioSessionManager.shared.configure(backgroundAudioEnabled: true)
        application.beginReceivingRemoteControlEvents()
        return true
    }

    func applicationWillTerminate(_ application: UIApplication) {
        application.endReceivingRemoteControlEvents()
    }
}
