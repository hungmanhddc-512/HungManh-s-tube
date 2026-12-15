import Combine
import MediaPlayer
import SwiftUI
import UIKit
import WebKit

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
    private var toastDismissTask: Task<Void, Never>?

    static let homeURL = URL(string: "https://m.youtube.com")!

    func goBack() {
        webView?.goBack()
    }

    func goForward() {
        webView?.goForward()
    }

    func goHome() {
        loadErrorMessage = nil
        webView?.load(URLRequest(url: Self.homeURL))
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
                    let ruleList = await AdBlockRules.compile()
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

struct YouTubeWebView: UIViewRepresentable {
    @ObservedObject var store: YouTubeWebViewStore
    @EnvironmentObject var settings: AppSettings

    private var scriptConfig: YouTubeScriptConfig {
        YouTubeScriptConfig(
            adBlockEnabled: settings.adBlockEnabled,
            backgroundAudioEnabled: settings.backgroundAudioEnabled,
            pipEnabled: settings.pipEnabled,
            hideShortsEnabled: settings.hideShortsEnabled,
            sponsorBlockEnabled: settings.sponsorBlockEnabled,
            autoDismissContinueWatching: settings.autoDismissContinueWatching
        )
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(store: store, settings: settings, initialConfig: scriptConfig)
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
        configuration.websiteDataStore = .default()

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 0.06, green: 0.06, blue: 0.06, alpha: 1.0)
        webView.scrollView.backgroundColor = UIColor(red: 0.06, green: 0.06, blue: 0.06, alpha: 1.0)
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic

        webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.6 Mobile/15E148 Safari/604.1"

        let refreshControl = UIRefreshControl()
        refreshControl.tintColor = .white
        refreshControl.addTarget(
            context.coordinator,
            action: #selector(Coordinator.handleRefresh(_:)),
            for: .valueChanged
        )
        webView.scrollView.refreshControl = refreshControl

        store.webView = webView
        context.coordinator.attach(to: webView)

        if settings.adBlockEnabled {
            Task { @MainActor in
                let ruleList = await AdBlockRules.compile()
                store.compiledRuleList = ruleList
                if let ruleList {
                    webView.configuration.userContentController.add(ruleList)
                }
                webView.load(URLRequest(url: YouTubeWebViewStore.homeURL))
            }
        } else {
            webView.load(URLRequest(url: YouTubeWebViewStore.homeURL))
        }

        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.syncSettingsIfNeeded(newConfig: scriptConfig)
    }

    // MARK: - Coordinator

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        private let store: YouTubeWebViewStore
        private let settings: AppSettings
        private weak var webView: WKWebView?

        private var observations: [NSKeyValueObservation] = []
        private var notificationObservers: [NSObjectProtocol] = []
        private var remoteCommandTargets: [(MPRemoteCommand, Any)] = []

        private var lastConfig: YouTubeScriptConfig
        private var lastSponsorCategories: [String]
        private var currentVideoId: String?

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

        init(store: YouTubeWebViewStore, settings: AppSettings, initialConfig: YouTubeScriptConfig) {
            self.store = store
            self.settings = settings
            self.lastConfig = initialConfig
            self.lastSponsorCategories = settings.activeSponsorCategories
            super.init()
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

        func syncSettingsIfNeeded(newConfig: YouTubeScriptConfig) {
            if newConfig != lastConfig {
                lastConfig = newConfig
                lastSponsorCategories = settings.activeSponsorCategories
                store.applySettings(config: newConfig, reloadAfter: true)
                return
            }

            let newCategories = settings.activeSponsorCategories
            if newCategories != lastSponsorCategories {
                lastSponsorCategories = newCategories
                if settings.sponsorBlockEnabled, let videoId = currentVideoId {
                    fetchAndInjectSponsorSegments(for: videoId)
                }
            }
        }

        @objc func handleRefresh(_ sender: UIRefreshControl) {
            webView?.reload()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                sender.endRefreshing()
            }
        }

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

        // MARK: - Background Audio & Lock Screen Remote Controls

        private func setupLifecycleObservers() {
            let nc = NotificationCenter.default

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
                    if self.settings.backgroundAudioEnabled {
                        self.webView?.evaluateJavaScript(
                            "window.__hmTubeHandleBackground && window.__hmTubeHandleBackground();",
                            completionHandler: nil
                        )
                    }
                }
            }

            let fgObserver = nc.addObserver(
                forName: UIApplication.willEnterForegroundNotification,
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

            notificationObservers = [bgObserver, fgObserver, resumeObserver]
        }

        private func setupRemoteCommands() {
            let commandCenter = MPRemoteCommandCenter.shared()
            commandCenter.playCommand.isEnabled = true
            commandCenter.pauseCommand.isEnabled = true
            commandCenter.togglePlayPauseCommand.isEnabled = true

            let playTarget = commandCenter.playCommand.addTarget { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.webView?.evaluateJavaScript(
                        "var v = document.querySelector('video'); if (v) { v.play().catch(function(){}); }",
                        completionHandler: nil
                    )
                }
                return .success
            }

            let pauseTarget = commandCenter.pauseCommand.addTarget { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.webView?.evaluateJavaScript(
                        "var v = document.querySelector('video'); if (v) { v.pause(); }",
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
            case "adBlocked":
                let count = body["count"] as? Int ?? 1
                settings.recordBlockedAd(count: count)

            case "videoChanged":
                let videoId = (body["videoId"] as? String) ?? ""
                currentVideoId = videoId.isEmpty ? nil : videoId
                if !videoId.isEmpty {
                    fetchAndInjectSponsorSegments(for: videoId)
                }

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
                UIApplication.shared.open(url)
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
                    webView.load(navigationAction.request)
                } else {
                    UIApplication.shared.open(url)
                }
            }
            return nil
        }

        private func isAllowedInAppHost(_ host: String) -> Bool {
            Self.allowedInAppDomains.contains { domain in
                host == domain || host.hasSuffix("." + domain)
            }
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
