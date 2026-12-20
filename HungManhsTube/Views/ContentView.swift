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
            LoadingProgressBar(webViewStore: webViewStore)

            ZStack(alignment: .bottom) {
                YouTubeWebView(
                    store: webViewStore,
                    settings: settings,
                    sleepTimer: sleepTimer,
                    scriptConfig: scriptConfig,
                    sponsorCategories: settings.activeSponsorCategories
                )
                .ignoresSafeArea(edges: .horizontal)

                ToastBanner(webViewStore: webViewStore)
                LoadErrorOverlay(webViewStore: webViewStore)
            }

            BottomControlBar(
                webViewStore: webViewStore,
                sleepTimer: sleepTimer,
                isShowingSettings: $isShowingSettings,
                isShowingSleepTimer: $isShowingSleepTimer
            )
        }
        .background(Color(red: 0.06, green: 0.06, blue: 0.06).ignoresSafeArea())
        .onAppear {
            sleepTimer.bind(webViewStore: webViewStore, settings: settings)
        }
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
        }
        .sheet(isPresented: $isShowingSleepTimer) {
            SleepTimerView(sleepTimer: sleepTimer)
                .environmentObject(settings)
                .presentationDetents([.medium, .large])
        }
    }
}

// MARK: - Isolated Subviews (prevents WKWebView updateUIView churn on progress / timer ticks)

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
            HStack(spacing: 3) {
                Image(systemName: sleepTimer.isActive ? "moon.zzz.fill" : "timer")
                    .font(.system(size: 13, weight: .semibold))
                if let badge = sleepTimer.compactBadgeText {
                    Text(badge)
                        .font(.caption2.monospacedDigit().weight(.bold))
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, sleepTimer.isActive ? 8 : 7)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(sleepTimer.isActive ? Color.orange.opacity(0.24) : Color.secondary.opacity(0.18))
            )
            .foregroundStyle(sleepTimer.isActive ? Color.orange : Color.primary)
        }
        .accessibilityLabel("Hẹn giờ tắt ứng dụng")
    }
}

private struct BottomControlBar: View {
    @EnvironmentObject var settings: AppSettings
    @ObservedObject var webViewStore: YouTubeWebViewStore
    let sleepTimer: SleepTimerManager
    @Binding var isShowingSettings: Bool
    @Binding var isShowingSleepTimer: Bool

    private var sessionBlockedTotal: Int {
        settings.sessionBlockedAds + settings.sessionSkippedSponsors
    }

    var body: some View {
        HStack(spacing: 2) {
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

            Spacer(minLength: 2)

            // Picture-in-Picture (PiP) button
            if settings.pipEnabled {
                Button {
                    webViewStore.togglePictureInPicture()
                } label: {
                    Image(systemName: webViewStore.isPiPActive ? "pip.exit" : "pip.enter")
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(webViewStore.isPiPActive ? Color.blue.opacity(0.28) : Color.secondary.opacity(0.18))
                        )
                        .foregroundStyle(webViewStore.isPiPActive ? Color.blue : Color.primary)
                }
                .accessibilityLabel("Bật hoặc tắt cửa sổ nổi PiP")
            }

            // Quick toggle for Background Audio
            Button {
                settings.backgroundAudioEnabled.toggle()
                webViewStore.showToast(
                    settings.backgroundAudioEnabled
                        ? "Đã bật phát nhạc nền khi tắt màn hình"
                        : "Đã tắt phát nhạc nền"
                )
            } label: {
                Image(systemName: settings.backgroundAudioEnabled ? "headphones" : "speaker.slash")
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(settings.backgroundAudioEnabled ? Color.red.opacity(0.22) : Color.secondary.opacity(0.18))
                    )
                    .foregroundStyle(settings.backgroundAudioEnabled ? Color.red : Color.secondary)
            }
            .padding(.leading, 3)
            .accessibilityLabel("Phát nhạc nền khi tắt màn hình")

            // Sleep Timer quick pill (isolated view so 1s timer ticks never re-render WKWebView)
            SleepTimerBarButton(sleepTimer: sleepTimer) {
                isShowingSleepTimer = true
            }
            .padding(.leading, 3)

            // AdBlock + SponsorBlock status pill
            Button {
                isShowingSettings = true
            } label: {
                HStack(spacing: 2) {
                    Image(systemName: settings.adBlockEnabled ? "shield.checkered" : "shield.slash")
                        .font(.system(size: 13, weight: .semibold))
                    if settings.adBlockEnabled && sessionBlockedTotal > 0 {
                        Text("\(sessionBlockedTotal)")
                            .font(.caption2.monospacedDigit().weight(.bold))
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(settings.adBlockEnabled ? Color.green.opacity(0.2) : Color.secondary.opacity(0.18))
                )
                .foregroundStyle(settings.adBlockEnabled ? Color.green : Color.secondary)
            }
            .padding(.leading, 3)
            .accessibilityLabel("Cài đặt chặn quảng cáo")

            barButton(
                systemImage: "gearshape.fill",
                label: "Cài đặt"
            ) {
                isShowingSettings = true
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 6)
        .padding(.bottom, 6)
        .background(Color(red: 0.08, green: 0.08, blue: 0.08))
        .overlay(alignment: .top) {
            Divider().background(Color.white.opacity(0.1))
        }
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
                .frame(width: 32, height: 34)
                .foregroundStyle(disabled ? Color.gray.opacity(0.4) : Color.primary)
        }
        .disabled(disabled)
        .accessibilityLabel(label)
    }
}
