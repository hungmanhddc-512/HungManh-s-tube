import SwiftUI

struct ContentView: View {
    @EnvironmentObject var settings: AppSettings
    // Plain reference (not @ObservedObject) so 1-second sleep timer ticks never re-render ContentView/WKWebView.
    let sleepTimer: SleepTimerManager
    @StateObject private var webViewStore = YouTubeWebViewStore()
    @State private var isShowingSettings = false
    @State private var isShowingSleepTimer = false

    init(sleepTimer: SleepTimerManager) {
        self.sleepTimer = sleepTimer
    }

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

    var body: some View {
        VStack(spacing: 0) {
            #if os(macOS)
            ControlBar(
                webViewStore: webViewStore,
                sleepTimer: sleepTimer,
                isShowingSettings: $isShowingSettings,
                isShowingSleepTimer: $isShowingSleepTimer
            )
            #endif

            LoadingProgressBar(webViewStore: webViewStore)

            ZStack(alignment: .bottom) {
                YouTubeWebView(
                    store: webViewStore,
                    settings: settings,
                    sleepTimer: sleepTimer,
                    scriptConfig: scriptConfig,
                    sponsorCategories: settings.activeSponsorCategories
                )
                #if os(iOS)
                .ignoresSafeArea(edges: .horizontal)
                #endif

                ToastBanner(webViewStore: webViewStore)
                LoadErrorOverlay(webViewStore: webViewStore)
            }

            #if os(iOS)
            ControlBar(
                webViewStore: webViewStore,
                sleepTimer: sleepTimer,
                isShowingSettings: $isShowingSettings,
                isShowingSleepTimer: $isShowingSleepTimer
            )
            #endif
        }
        #if os(iOS)
        .background(Color(red: 0.06, green: 0.06, blue: 0.06).ignoresSafeArea())
        #else
        .background(Color(red: 0.06, green: 0.06, blue: 0.06))
        .frame(minWidth: 820, minHeight: 540)
        #endif
        .onAppear {
            sleepTimer.bind(webViewStore: webViewStore, settings: settings)
        }
        #if os(macOS)
        .onReceive(NotificationCenter.default.publisher(for: .hmTubeMacGoHome)) { _ in
            webViewStore.goHome()
        }
        .onReceive(NotificationCenter.default.publisher(for: .hmTubeMacReload)) { _ in
            webViewStore.reload()
        }
        .onReceive(NotificationCenter.default.publisher(for: .hmTubeMacGoBack)) { _ in
            webViewStore.goBack()
        }
        .onReceive(NotificationCenter.default.publisher(for: .hmTubeMacGoForward)) { _ in
            webViewStore.goForward()
        }
        .onReceive(NotificationCenter.default.publisher(for: .hmTubeMacTogglePiP)) { _ in
            webViewStore.togglePictureInPicture()
        }
        .onReceive(NotificationCenter.default.publisher(for: .hmTubeMacOpenSleepTimer)) { _ in
            isShowingSleepTimer = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .hmTubeMacOpenSettings)) { _ in
            isShowingSettings = true
        }
        #endif
        .sheet(isPresented: $isShowingSettings) {
            SettingsView(
                webViewStore: webViewStore,
                sleepTimer: sleepTimer,
                onOpenSleepTimer: {
                    isShowingSettings = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        isShowingSleepTimer = true
                    }
                }
            )
            .environmentObject(settings)
            #if os(macOS)
            .frame(minWidth: 480, minHeight: 560)
            #endif
        }
        .sheet(isPresented: $isShowingSleepTimer) {
            SleepTimerView(sleepTimer: sleepTimer)
                .environmentObject(settings)
                #if os(iOS)
                .presentationDetents([.medium, .large])
                #elseif os(macOS)
                .frame(minWidth: 440, minHeight: 520)
                #endif
        }
    }
}

// MARK: - Isolated Subviews (prevents WKWebView update churn on progress / timer ticks)

private struct LoadingProgressBar: View {
    @ObservedObject var webViewStore: YouTubeWebViewStore

    var body: some View {
        if webViewStore.isLoading && webViewStore.estimatedProgress < 1.0 {
            ProgressView(value: webViewStore.estimatedProgress)
                .progressViewStyle(.linear)
                .tint(.red)
                .frame(height: 2)
        }
    }
}

private struct ToastBanner: View {
    @ObservedObject var webViewStore: YouTubeWebViewStore

    var body: some View {
        Group {
            if let toast = webViewStore.toastMessage {
                Text(toast)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.88))
                            .overlay(
                                Capsule()
                                    .stroke(Color.white.opacity(0.18), lineWidth: 1)
                            )
                    )
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: webViewStore.toastMessage)
    }
}

private struct LoadErrorOverlay: View {
    @ObservedObject var webViewStore: YouTubeWebViewStore

    var body: some View {
        if let message = webViewStore.loadErrorMessage {
            VStack(spacing: 14) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 40))
                    .foregroundStyle(.red)
                Text("Không thể tải Hùng Mạnh's Tube")
                    .font(.headline)
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                Button("Thử lại") {
                    webViewStore.reload()
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.ultraThinMaterial)
        }
    }
}

private struct SleepTimerBarButton: View {
    @ObservedObject var sleepTimer: SleepTimerManager
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: sleepTimer.isActive ? "moon.zzz.fill" : "timer")
                    .font(.system(size: 13, weight: .semibold))
                if let badge = sleepTimer.compactBadgeText {
                    Text(badge)
                        .font(.caption2.monospacedDigit().weight(.bold))
                        .lineLimit(1)
                } else {
                    #if os(macOS)
                    Text("Hẹn giờ")
                        .font(.caption.weight(.medium))
                    #endif
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(sleepTimer.isActive ? Color.orange.opacity(0.24) : Color.secondary.opacity(0.18))
            )
            .foregroundStyle(sleepTimer.isActive ? Color.orange : Color.primary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Hẹn giờ tắt ứng dụng")
    }
}

private struct ControlBar: View {
    @EnvironmentObject var settings: AppSettings
    @ObservedObject var webViewStore: YouTubeWebViewStore
    let sleepTimer: SleepTimerManager
    @Binding var isShowingSettings: Bool
    @Binding var isShowingSleepTimer: Bool

    private var sessionBlockedTotal: Int {
        settings.sessionBlockedAds + settings.sessionSkippedSponsors
    }

    var body: some View {
        HStack(spacing: 4) {
            barButton(
                systemImage: "chevron.left",
                label: "Quay lại",
                disabled: !webViewStore.canGoBack
            ) {
                webViewStore.goBack()
            }

            barButton(
                systemImage: "chevron.right",
                label: "Tiếp",
                disabled: !webViewStore.canGoForward
            ) {
                webViewStore.goForward()
            }

            barButton(
                systemImage: "house.fill",
                label: "Trang chủ"
            ) {
                webViewStore.goHome()
            }

            barButton(
                systemImage: "arrow.clockwise",
                label: "Tải lại"
            ) {
                webViewStore.reload()
            }

            #if os(macOS)
            Spacer(minLength: 12)
            HStack(spacing: 6) {
                Image(systemName: "play.rectangle.fill")
                    .foregroundStyle(.red)
                Text("Hùng Mạnh's Tube")
                    .font(.subheadline.weight(.bold))
            }
            Spacer(minLength: 12)
            #else
            Spacer(minLength: 2)
            #endif

            // Picture-in-Picture (PiP) button
            if settings.pipEnabled {
                Button {
                    webViewStore.togglePictureInPicture()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: webViewStore.isPiPActive ? "pip.exit" : "pip.enter")
                            .font(.system(size: 13, weight: .semibold))
                        #if os(macOS)
                        Text("PiP")
                            .font(.caption.weight(.medium))
                        #endif
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(webViewStore.isPiPActive ? Color.blue.opacity(0.28) : Color.secondary.opacity(0.18))
                    )
                    .foregroundStyle(webViewStore.isPiPActive ? Color.blue : Color.primary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Bật hoặc tắt cửa sổ nổi PiP")
            }

            // Quick toggle for Background Playback
            Button {
                settings.backgroundAudioEnabled.toggle()
                #if os(macOS)
                webViewStore.showToast(
                    settings.backgroundAudioEnabled
                        ? "Đã bật phát nền khi ẩn cửa sổ"
                        : "Đã tắt phát nền"
                )
                #else
                webViewStore.showToast(
                    settings.backgroundAudioEnabled
                        ? "Đã bật phát nhạc nền khi tắt màn hình"
                        : "Đã tắt phát nhạc nền"
                )
                #endif
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: settings.backgroundAudioEnabled ? "headphones" : "speaker.slash")
                        .font(.system(size: 13, weight: .semibold))
                    #if os(macOS)
                    Text("Chạy nền")
                        .font(.caption.weight(.medium))
                    #endif
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(settings.backgroundAudioEnabled ? Color.red.opacity(0.22) : Color.secondary.opacity(0.18))
                )
                .foregroundStyle(settings.backgroundAudioEnabled ? Color.red : Color.secondary)
            }
            .buttonStyle(.plain)
            .padding(.leading, 2)
            .accessibilityLabel("Phát nền")

            // Sleep Timer quick pill
            SleepTimerBarButton(sleepTimer: sleepTimer) {
                isShowingSleepTimer = true
            }
            .padding(.leading, 2)

            // AdBlock + SponsorBlock status pill
            Button {
                isShowingSettings = true
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: settings.adBlockEnabled ? "shield.checkered" : "shield.slash")
                        .font(.system(size: 13, weight: .semibold))
                    if settings.adBlockEnabled && sessionBlockedTotal > 0 {
                        Text("\(sessionBlockedTotal)")
                            .font(.caption2.monospacedDigit().weight(.bold))
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(settings.adBlockEnabled ? Color.green.opacity(0.2) : Color.secondary.opacity(0.18))
                )
                .foregroundStyle(settings.adBlockEnabled ? Color.green : Color.secondary)
            }
            .buttonStyle(.plain)
            .padding(.leading, 2)
            .accessibilityLabel("Cài đặt chặn quảng cáo")

            barButton(
                systemImage: "gearshape.fill",
                label: "Cài đặt"
            ) {
                isShowingSettings = true
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color(red: 0.08, green: 0.08, blue: 0.08))
        #if os(macOS)
        .overlay(alignment: .bottom) {
            Divider().background(Color.white.opacity(0.12))
        }
        #else
        .overlay(alignment: .top) {
            Divider().background(Color.white.opacity(0.1))
        }
        #endif
    }

    private func barButton(
        systemImage: String,
        label: String,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .medium))
                .frame(width: 30, height: 30)
                .foregroundStyle(disabled ? Color.gray.opacity(0.4) : Color.primary)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .accessibilityLabel(label)
    }
}
