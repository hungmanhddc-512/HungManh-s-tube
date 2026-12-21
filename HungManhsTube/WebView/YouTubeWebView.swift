import Combine
import MediaPlayer
import SwiftUI
import WebKit
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

@MainActor
final class YouTubeWebViewStore: ObservableObject {
    @Published var canGoBack: Bool = false
    @Published var canGoForward: Bool = false
    @Published var isLoading: Bool = false
    @Published var estimatedProgress: Double = 0.0
    @Published var currentURL: URL?
    @Published var loadErrorMessage: String?
    @Published var isPiPActive: Bool = false
    @Published var toastMessage: String?

    fileprivate weak var webView: WKWebView?
    fileprivate var compiledRuleList: WKContentRuleList?
    fileprivate var onStopForSleep: (() -> Void)?
    private var toastDismissTask: Task<Void, Never>?

    #if os(macOS)
    static let homeURL = URL(string: "https://www.youtube.com/?hl=vi&gl=VN")!
    #else
    static let homeURL = URL(string: "https://m.youtube.com/?hl=vi&gl=VN")!
    #endif

    static func makeRequest(url: URL) -> URLRequest {
        var request = URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 30)
        request.setValue("vi-VN,vi;q=0.9", forHTTPHeaderField: "Accept-Language")
        return request
    }

    func goBack() {
        webView?.goBack()
    }

    func goForward() {
        webView?.goForward()
    }

    func goHome() {
        loadErrorMessage = nil
        webView?.load(Self.makeRequest(url: Self.homeURL))
    }

    func reload() {
        loadErrorMessage = nil
        if webView?.url != nil {
            webView?.reload()
        } else {
            goHome()
        }
    }

    func togglePictureInPicture() {
        webView?.evaluateJavaScript(
            "window.__hmTubeTogglePiP && window.__hmTubeTogglePiP();",
            completionHandler: nil
        )
    }

    func fadeOutAudio(durationMs: Int) {
        webView?.evaluateJavaScript(
            "window.__hmTubeFadeOutAudio && window.__hmTubeFadeOutAudio(\(durationMs));",
            completionHandler: nil
        )
    }

    func restoreVolumeAfterFade() {
        webView?.evaluateJavaScript(
            "window.__hmTubeRestoreVolume && window.__hmTubeRestoreVolume();",
            completionHandler: nil
        )
    }

    func stopPlaybackForSleep() {
        onStopForSleep?()
        webView?.evaluateJavaScript(
            "window.__hmTubeSleepStop && window.__hmTubeSleepStop();",
            completionHandler: nil
        )
    }

    func showToast(_ message: String) {
        guard !message.isEmpty else { return }
        toastDismissTask?.cancel()
        toastMessage = message
        toastDismissTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            if !Task.isCancelled {
                self.toastMessage = nil
            }
        }
    }

    func applySettings(config: YouTubeScriptConfig, reloadAfter: Bool = true) {
        guard let webView else { return }
        let controller = webView.configuration.userContentController
        controller.removeAllUserScripts()
        controller.removeAllContentRuleLists()

        let scripts = YouTubeScripts.makeScripts(config: config)
        for script in scripts {
            controller.addUserScript(script)
        }

        if config.adBlockEnabled {
            if let compiledRuleList {
                controller.add(compiledRuleList)
                if reloadAfter {
                    webView.reload()
                }
            } else {
                Task { @MainActor in
                    let ruleList = await AdBlockRules.loadOrCompile()
                    self.compiledRuleList = ruleList
                    if let ruleList {
                        controller.add(ruleList)
                    }
                    if reloadAfter {
                        webView.reload()
                    }
                }
            }
        } else if reloadAfter {
            webView.reload()
        }
    }

    func clearWebData() async {
        let dataStore = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        let records = await dataStore.dataRecords(ofTypes: types)
        await dataStore.removeData(ofTypes: types, for: records)
        await SponsorBlockService.shared.clearCache()
        goHome()
    }
}

#if os(iOS)
struct YouTubeWebView: UIViewRepresentable {
    let store: YouTubeWebViewStore
    let settings: AppSettings
    let sleepTimer: SleepTimerManager
    let scriptConfig: YouTubeScriptConfig
    let sponsorCategories: [String]

    func makeCoordinator() -> YouTubeWebViewCoordinator {
        YouTubeWebViewCoordinator(
            store: store,
            settings: settings,
            sleepTimer: sleepTimer,
            initialConfig: scriptConfig,
            initialCategories: sponsorCategories
        )
    }

    func makeUIView(context: Context) -> WKWebView {
        let userContentController = WKUserContentController()
        let weakHandler = WeakScriptMessageHandler(delegate: context.coordinator)
        userContentController.add(weakHandler, name: YouTubeScripts.messageHandlerName)

        let scripts = YouTubeScripts.makeScripts(config: scriptConfig)
        for script in scripts {
            userContentController.addUserScript(script)
        }

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = userContentController
        configuration.allowsInlineMediaPlayback = true
        configuration.allowsAirPlayForMediaPlayback = true
        configuration.allowsPictureInPictureMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.suppressesIncrementalRendering = false
        configuration.websiteDataStore = .default()
        configuration.applicationNameForUserAgent = "Version/18.2 Mobile/15E148 Safari/604.1"

        let darkColor = UIColor(red: 0.06, green: 0.06, blue: 0.06, alpha: 1.0)
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = true
        webView.backgroundColor = darkColor
        webView.underPageBackgroundColor = darkColor
        webView.scrollView.backgroundColor = darkColor
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic
        webView.scrollView.decelerationRate = .normal

        let refreshControl = UIRefreshControl()
        refreshControl.tintColor = .white
        refreshControl.addTarget(
            context.coordinator,
            action: #selector(YouTubeWebViewCoordinator.handleRefresh(_:)),
            for: .valueChanged
        )
        webView.scrollView.refreshControl = refreshControl

        store.webView = webView
        context.coordinator.attach(to: webView)

        let initialRequest = YouTubeWebViewStore.makeRequest(url: YouTubeWebViewStore.homeURL)
        if scriptConfig.adBlockEnabled {
            Task { @MainActor in
                let ruleList = await AdBlockRules.loadOrCompile()
                store.compiledRuleList = ruleList
                if let ruleList {
                    webView.configuration.userContentController.add(ruleList)
                }
                webView.load(initialRequest)
            }
        } else {
            webView.load(initialRequest)
        }

        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.syncSettingsIfNeeded(
            newConfig: scriptConfig,
            newCategories: sponsorCategories
        )
    }
}
#elseif os(macOS)
struct YouTubeWebView: NSViewRepresentable {
    let store: YouTubeWebViewStore
    let settings: AppSettings
    let sleepTimer: SleepTimerManager
    let scriptConfig: YouTubeScriptConfig
    let sponsorCategories: [String]

    func makeCoordinator() -> YouTubeWebViewCoordinator {
        YouTubeWebViewCoordinator(
            store: store,
            settings: settings,
            sleepTimer: sleepTimer,
            initialConfig: scriptConfig,
            initialCategories: sponsorCategories
        )
    }

    func makeNSView(context: Context) -> WKWebView {
        let userContentController = WKUserContentController()
        let weakHandler = WeakScriptMessageHandler(delegate: context.coordinator)
        userContentController.add(weakHandler, name: YouTubeScripts.messageHandlerName)

        let scripts = YouTubeScripts.makeScripts(config: scriptConfig)
        for script in scripts {
            userContentController.addUserScript(script)
        }

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = userContentController
        configuration.allowsAirPlayForMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.suppressesIncrementalRendering = false
        configuration.preferences.isElementFullscreenEnabled = true
        configuration.websiteDataStore = .default()
        configuration.applicationNameForUserAgent = "Version/18.2 Safari/605.1.15"

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.underPageBackgroundColor = NSColor(red: 0.06, green: 0.06, blue: 0.06, alpha: 1.0)

        store.webView = webView
        context.coordinator.attach(to: webView)

        let initialRequest = YouTubeWebViewStore.makeRequest(url: YouTubeWebViewStore.homeURL)
        if scriptConfig.adBlockEnabled {
            Task { @MainActor in
                let ruleList = await AdBlockRules.loadOrCompile()
                store.compiledRuleList = ruleList
                if let ruleList {
                    webView.configuration.userContentController.add(ruleList)
                }
                webView.load(initialRequest)
            }
        } else {
            webView.load(initialRequest)
        }

        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        context.coordinator.syncSettingsIfNeeded(
            newConfig: scriptConfig,
            newCategories: sponsorCategories
        )
    }
}
#endif

// MARK: - Shared Coordinator (iOS + macOS)

@MainActor
final class YouTubeWebViewCoordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    private let store: YouTubeWebViewStore
    private let settings: AppSettings
    private let sleepTimer: SleepTimerManager
    private weak var webView: WKWebView?

    private var observations: [NSKeyValueObservation] = []
    private var notificationObservers: [NSObjectProtocol] = []
    private var remoteCommandTargets: [(MPRemoteCommand, Any)] = []

    private var lastConfig: YouTubeScriptConfig
    private var lastSponsorCategories: [String]
    private var currentVideoId: String?

    private var isMediaPlaying = false
    #if os(iOS)
    private var backgroundTaskID: UIBackgroundTaskIdentifier = .invalid
    private var backgroundResumeWorkItems: [DispatchWorkItem] = []
    #endif

    private static let allowedInAppDomains: [String] = [
        "youtube.com",
        "youtu.be",
        "accounts.google.com",
        "accounts.youtube.com",
        "consent.youtube.com",
        "consent.google.com",
        "myaccount.google.com",
        "gds.google.com",
        "googleapis.com",
        "gstatic.com"
    ]

    init(
        store: YouTubeWebViewStore,
        settings: AppSettings,
        sleepTimer: SleepTimerManager,
        initialConfig: YouTubeScriptConfig,
        initialCategories: [String]
    ) {
        self.store = store
        self.settings = settings
        self.sleepTimer = sleepTimer
        self.lastConfig = initialConfig
        self.lastSponsorCategories = initialCategories
        super.init()
        store.onStopForSleep = { [weak self] in
            self?.isMediaPlaying = false
            #if os(iOS)
            self?.cancelBackgroundRecovery()
            #endif
        }
        setupLifecycleObservers()
        setupRemoteCommands()
    }

    deinit {
        observations.forEach { $0.invalidate() }
        notificationObservers.forEach { NotificationCenter.default.removeObserver($0) }
        remoteCommandTargets.forEach { command, target in
            command.removeTarget(target)
        }
    }

    func attach(to webView: WKWebView) {
        self.webView = webView

        observations = [
            webView.observe(\.canGoBack, options: [.new]) { [weak self] wv, _ in
                Task { @MainActor in self?.store.canGoBack = wv.canGoBack }
            },
            webView.observe(\.canGoForward, options: [.new]) { [weak self] wv, _ in
                Task { @MainActor in self?.store.canGoForward = wv.canGoForward }
            },
            webView.observe(\.isLoading, options: [.new]) { [weak self] wv, _ in
                Task { @MainActor in self?.store.isLoading = wv.isLoading }
            },
            webView.observe(\.estimatedProgress, options: [.new]) { [weak self] wv, _ in
                Task { @MainActor in self?.store.estimatedProgress = wv.estimatedProgress }
            },
            webView.observe(\.url, options: [.new]) { [weak self] wv, _ in
                Task { @MainActor in self?.store.currentURL = wv.url }
            }
        ]
    }

    func syncSettingsIfNeeded(newConfig: YouTubeScriptConfig, newCategories: [String]) {
        if newConfig != lastConfig {
            lastConfig = newConfig
            lastSponsorCategories = newCategories
            store.applySettings(config: newConfig, reloadAfter: true)
            return
        }

        if newCategories != lastSponsorCategories {
            lastSponsorCategories = newCategories
            if settings.sponsorBlockEnabled, let videoId = currentVideoId {
                fetchAndInjectSponsorSegments(for: videoId)
            }
        }
    }

    #if os(iOS)
    @objc func handleRefresh(_ sender: UIRefreshControl) {
        webView?.reload()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            sender.endRefreshing()
        }
    }
    #endif

    // MARK: - SponsorBlock Native Fetch

    private func fetchAndInjectSponsorSegments(for videoId: String) {
        guard settings.sponsorBlockEnabled, !videoId.isEmpty else { return }
        let categories = settings.activeSponsorCategories

        Task { @MainActor [weak self] in
            let segments = await SponsorBlockService.shared.fetchSegments(
                for: videoId,
                categories: categories
            )
            guard let self, self.currentVideoId == videoId else { return }

            guard
                let videoIdJSONData = try? JSONEncoder().encode(videoId),
                let videoIdJSON = String(data: videoIdJSONData, encoding: .utf8),
                let segmentsJSONData = try? JSONEncoder().encode(segments),
                let segmentsJSON = String(data: segmentsJSONData, encoding: .utf8)
            else { return }

            let js = "window.__hmTubeSetSponsorSegments && window.__hmTubeSetSponsorSegments(\(videoIdJSON), \(segmentsJSON));"
            self.webView?.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    // MARK: - Lifecycle & Background Playback

    #if os(iOS)
    private func beginBackgroundRecoveryTask() {
        guard backgroundTaskID == .invalid else { return }
        backgroundTaskID = UIApplication.shared.beginBackgroundTask(withName: "HungManhsTubeBackgroundAudio") { [weak self] in
            Task { @MainActor [weak self] in
                self?.endBackgroundRecoveryTask()
            }
        }
    }

    private func endBackgroundRecoveryTask() {
        if backgroundTaskID != .invalid {
            let id = backgroundTaskID
            backgroundTaskID = .invalid
            UIApplication.shared.endBackgroundTask(id)
        }
    }

    private func cancelBackgroundRecovery() {
        backgroundResumeWorkItems.forEach { $0.cancel() }
        backgroundResumeWorkItems.removeAll()
        AudioSessionManager.shared.stopTransitionKeepAlive()
        endBackgroundRecoveryTask()
    }

    private func scheduleBackgroundPlaybackRecovery() {
        guard settings.backgroundAudioEnabled else { return }

        beginBackgroundRecoveryTask()
        AudioSessionManager.shared.startTransitionKeepAlive(maxDuration: 2.8)

        backgroundResumeWorkItems.forEach { $0.cancel() }
        backgroundResumeWorkItems.removeAll()

        let delays: [TimeInterval] = [0.08, 0.28, 0.60, 1.05, 1.60, 2.20]
        for (index, delay) in delays.enumerated() {
            let isLast = index == delays.count - 1
            let item = DispatchWorkItem { [weak self] in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.webView?.evaluateJavaScript(
                        "window.__hmTubeEnsureBackgroundPlay ? window.__hmTubeEnsureBackgroundPlay() : 'stopped';"
                    ) { [weak self] result, _ in
                        Task { @MainActor [weak self] in
                            guard let self else { return }
                            let status = (result as? String) ?? "stopped"
                            if status == "playing" || status == "stopped" || isLast {
                                self.cancelBackgroundRecovery()
                            }
                        }
                    }
                }
            }
            backgroundResumeWorkItems.append(item)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
        }
    }
    #endif

    private func setupLifecycleObservers() {
        let nc = NotificationCenter.default

        #if os(iOS)
        let resignObserver = nc.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.settings.backgroundAudioEnabled else { return }
                if self.isMediaPlaying {
                    self.beginBackgroundRecoveryTask()
                    AudioSessionManager.shared.startTransitionKeepAlive(maxDuration: 2.8)
                }
                self.webView?.evaluateJavaScript(
                    "window.__hmTubeWillBackground ? window.__hmTubeWillBackground() : false;"
                ) { [weak self] result, _ in
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        if let playing = result as? Bool, playing {
                            self.isMediaPlaying = true
                            self.beginBackgroundRecoveryTask()
                            AudioSessionManager.shared.startTransitionKeepAlive(maxDuration: 2.8)
                        }
                    }
                }
            }
        }

        let bgObserver = nc.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.settings.backgroundAudioEnabled || self.settings.pipEnabled {
                    AudioSessionManager.shared.activateForBackground()
                }
                if self.settings.backgroundAudioEnabled && self.isMediaPlaying {
                    self.scheduleBackgroundPlaybackRecovery()
                }
            }
        }

        let activeObserver = nc.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.cancelBackgroundRecovery()
                self.webView?.evaluateJavaScript(
                    "window.__hmTubeHandleForeground && window.__hmTubeHandleForeground();",
                    completionHandler: nil
                )
            }
        }

        let fgObserver = nc.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.cancelBackgroundRecovery()
                self?.webView?.evaluateJavaScript(
                    "window.__hmTubeHandleForeground && window.__hmTubeHandleForeground();",
                    completionHandler: nil
                )
            }
        }

        let resumeObserver = nc.addObserver(
            forName: .hmTubeShouldResumePlayback,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.settings.backgroundAudioEnabled else { return }
                self.webView?.evaluateJavaScript(
                    "window.__hmTubeResumePlayback && window.__hmTubeResumePlayback();",
                    completionHandler: nil
                )
            }
        }

        notificationObservers = [resignObserver, bgObserver, activeObserver, fgObserver, resumeObserver]
        #elseif os(macOS)
        let hideObserver = nc.addObserver(
            forName: NSApplication.didHideNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.settings.backgroundAudioEnabled, self.isMediaPlaying else { return }
                self.webView?.evaluateJavaScript(
                    "window.__hmTubeEnsureBackgroundPlay && window.__hmTubeEnsureBackgroundPlay();",
                    completionHandler: nil
                )
            }
        }

        let activeObserver = nc.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.webView?.evaluateJavaScript(
                    "window.__hmTubeHandleForeground && window.__hmTubeHandleForeground();",
                    completionHandler: nil
                )
            }
        }

        notificationObservers = [hideObserver, activeObserver]
        #endif
    }

    private func setupRemoteCommands() {
        let commandCenter = MPRemoteCommandCenter.shared()
        commandCenter.playCommand.isEnabled = true
        commandCenter.pauseCommand.isEnabled = true
        commandCenter.togglePlayPauseCommand.isEnabled = true

        let playTarget = commandCenter.playCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.isMediaPlaying = true
                self?.webView?.evaluateJavaScript(
                    "window.__hmTubeRemotePlay && window.__hmTubeRemotePlay();",
                    completionHandler: nil
                )
            }
            return .success
        }

        let pauseTarget = commandCenter.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.isMediaPlaying = false
                #if os(iOS)
                self?.cancelBackgroundRecovery()
                #endif
                self?.webView?.evaluateJavaScript(
                    "window.__hmTubeRemotePause && window.__hmTubeRemotePause();",
                    completionHandler: nil
                )
            }
            return .success
        }

        let toggleTarget = commandCenter.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.webView?.evaluateJavaScript(
                    "window.__hmTubeTogglePlayPause && window.__hmTubeTogglePlayPause();",
                    completionHandler: nil
                )
            }
            return .success
        }

        remoteCommandTargets = [
            (commandCenter.playCommand, playTarget),
            (commandCenter.pauseCommand, pauseTarget),
            (commandCenter.togglePlayPauseCommand, toggleTarget)
        ]
    }

    // MARK: - WKScriptMessageHandler

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        guard message.name == YouTubeScripts.messageHandlerName,
              let body = message.body as? [String: Any],
              let type = body["type"] as? String
        else { return }

        switch type {
        case "playbackState":
            if let playing = body["playing"] as? Bool {
                isMediaPlaying = playing
            }

        case "adBlocked":
            let count = body["count"] as? Int ?? 1
            settings.recordBlockedAd(count: count)

        case "videoChanged":
            let videoId = (body["videoId"] as? String) ?? ""
            currentVideoId = videoId.isEmpty ? nil : videoId
            if !videoId.isEmpty {
                fetchAndInjectSponsorSegments(for: videoId)
            }

        case "videoEnded":
            isMediaPlaying = false
            sleepTimer.handleVideoEnded()

        case "sponsorSkipped":
            settings.recordSkippedSponsor(count: 1)

        case "pipStatus":
            let active = body["active"] as? Bool ?? false
            store.isPiPActive = active
            if let msg = body["message"] as? String, !msg.isEmpty {
                store.showToast(msg)
            }

        default:
            break
        }
    }

    // MARK: - WKNavigationDelegate

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }

        let scheme = (url.scheme ?? "").lowercased()
        if scheme == "about" || scheme == "blob" || scheme == "data" {
            decisionHandler(.allow)
            return
        }

        if scheme != "http" && scheme != "https" {
            decisionHandler(.cancel)
            return
        }

        if navigationAction.targetFrame?.isMainFrame == true,
           let host = url.host?.lowercased(),
           !isAllowedInAppHost(host) {
            openExternalURL(url)
            decisionHandler(.cancel)
            return
        }

        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        store.loadErrorMessage = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handleLoadError(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        handleLoadError(error)
    }

    private func handleLoadError(_ error: Error) {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return
        }
        if nsError.domain == "WebKitErrorDomain" && nsError.code == 102 {
            return
        }
        store.loadErrorMessage = error.localizedDescription
    }

    // MARK: - WKUIDelegate

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            if let host = url.host?.lowercased(), isAllowedInAppHost(host) {
                webView.load(YouTubeWebViewStore.makeRequest(url: url))
            } else {
                openExternalURL(url)
            }
        }
        return nil
    }

    private func openExternalURL(_ url: URL) {
        #if os(iOS)
        UIApplication.shared.open(url)
        #elseif os(macOS)
        NSWorkspace.shared.open(url)
        #endif
    }

    private func isAllowedInAppHost(_ host: String) -> Bool {
        Self.allowedInAppDomains.contains { domain in
            host == domain || host.hasSuffix("." + domain)
        }
    }
}

private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    private weak var delegate: WKScriptMessageHandler?

    init(delegate: WKScriptMessageHandler) {
        self.delegate = delegate
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        delegate?.userContentController(userContentController, didReceive: message)
    }
}
