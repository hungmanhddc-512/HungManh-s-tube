import SwiftUI
#if os(macOS)
import AppKit
#endif

@main
struct HungManhsTubeApp: App {
    #if os(iOS)
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    #elseif os(macOS)
    @NSApplicationDelegateAdaptor(MacAppDelegate.self) var appDelegate
    #endif

    @StateObject private var settings = AppSettings()
    @StateObject private var sleepTimer = SleepTimerManager()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup("Hùng Mạnh's Tube") {
            ContentView(sleepTimer: sleepTimer)
                .environmentObject(settings)
                .environment(\.locale, Locale(identifier: "vi_VN"))
                .preferredColorScheme(settings.colorSchemePreference.colorScheme)
                #if os(iOS)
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
                #endif
                .onChange(of: scenePhase) { newPhase in
                    handleScenePhaseChange(newPhase)
                }
        }
        #if os(macOS)
        .defaultSize(width: 1280, height: 820)
        .commands {
            CommandMenu("Điều khiển") {
                Button("Trang chủ") {
                    NotificationCenter.default.post(name: .hmTubeMacGoHome, object: nil)
                }
                .keyboardShortcut("h", modifiers: [.command, .shift])

                Button("Tải lại trang") {
                    NotificationCenter.default.post(name: .hmTubeMacReload, object: nil)
                }
                .keyboardShortcut("r", modifiers: .command)

                Divider()

                Button("Quay lại") {
                    NotificationCenter.default.post(name: .hmTubeMacGoBack, object: nil)
                }
                .keyboardShortcut("[", modifiers: .command)

                Button("Đi tiếp") {
                    NotificationCenter.default.post(name: .hmTubeMacGoForward, object: nil)
                }
                .keyboardShortcut("]", modifiers: .command)

                Divider()

                Button("Bật / Tắt cửa sổ nổi (PiP)") {
                    NotificationCenter.default.post(name: .hmTubeMacTogglePiP, object: nil)
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])

                Button("Hẹn giờ tắt ứng dụng...") {
                    NotificationCenter.default.post(name: .hmTubeMacOpenSleepTimer, object: nil)
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])

                Button("Cài đặt...") {
                    NotificationCenter.default.post(name: .hmTubeMacOpenSettings, object: nil)
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
        #endif
    }

    private func handleScenePhaseChange(_ phase: ScenePhase) {
        switch phase {
        case .active:
            sleepTimer.checkExpirationIfNeeded()
            #if os(iOS)
            let needsPlaybackSession = settings.backgroundAudioEnabled || settings.pipEnabled
            AudioSessionManager.shared.configure(backgroundAudioEnabled: needsPlaybackSession)
            #endif
        case .background:
            #if os(iOS)
            let needsPlaybackSession = settings.backgroundAudioEnabled || settings.pipEnabled
            if needsPlaybackSession {
                AudioSessionManager.shared.activateForBackground()
            }
            #endif
        case .inactive:
            break
        @unknown default:
            break
        }
    }
}

#if os(iOS)
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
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
#elseif os(macOS)
final class MacAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        URLCache.shared = URLCache(
            memoryCapacity: 64 * 1024 * 1024,
            diskCapacity: 300 * 1024 * 1024,
            diskPath: "HungManhsTubeMacCache"
        )
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

extension Notification.Name {
    static let hmTubeMacGoHome = Notification.Name("hmTubeMacGoHome")
    static let hmTubeMacReload = Notification.Name("hmTubeMacReload")
    static let hmTubeMacGoBack = Notification.Name("hmTubeMacGoBack")
    static let hmTubeMacGoForward = Notification.Name("hmTubeMacGoForward")
    static let hmTubeMacTogglePiP = Notification.Name("hmTubeMacTogglePiP")
    static let hmTubeMacOpenSleepTimer = Notification.Name("hmTubeMacOpenSleepTimer")
    static let hmTubeMacOpenSettings = Notification.Name("hmTubeMacOpenSettings")
}
#endif
