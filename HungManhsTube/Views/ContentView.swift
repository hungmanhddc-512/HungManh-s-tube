import SwiftUI

struct ContentView: View {
    @EnvironmentObject var settings: AppSettings
    @StateObject private var webViewStore = YouTubeWebViewStore()
    @State private var isShowingSettings = false

    private var sessionBlockedTotal: Int {
        settings.sessionBlockedAds + settings.sessionSkippedSponsors
    }

    var body: some View {
        VStack(spacing: 0) {
            if webViewStore.isLoading && webViewStore.estimatedProgress < 1.0 {
                ProgressView(value: webViewStore.estimatedProgress)
                    .progressViewStyle(.linear)
                    .tint(.red)
                    .frame(height: 2)
            }

            ZStack(alignment: .bottom) {
                YouTubeWebView(store: webViewStore)
                    .ignoresSafeArea(edges: .horizontal)

                if let toast = webViewStore.toastMessage {
                    Text(toast)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(
                            Capsule()
                                .fill(Color.black.opacity(0.86))
                                .overlay(
                                    Capsule()
                                        .stroke(Color.white.opacity(0.18), lineWidth: 1)
                                )
                        )
                        .padding(.horizontal, 16)
                        .padding(.bottom, 14)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if let errorMessage = webViewStore.loadErrorMessage {
                    errorOverlay(message: errorMessage)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: webViewStore.toastMessage)

            bottomControlBar
        }
        .background(Color(red: 0.06, green: 0.06, blue: 0.06).ignoresSafeArea())
        .sheet(isPresented: $isShowingSettings) {
            SettingsView(webViewStore: webViewStore)
                .environmentObject(settings)
        }
    }

    private var bottomControlBar: some View {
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
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.horizontal, 9)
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
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: settings.backgroundAudioEnabled ? "headphones" : "speaker.slash")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Nền")
                        .font(.caption2.weight(.semibold))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(settings.backgroundAudioEnabled ? Color.red.opacity(0.22) : Color.secondary.opacity(0.18))
                )
                .foregroundStyle(settings.backgroundAudioEnabled ? Color.red : Color.secondary)
            }
            .padding(.leading, 4)
            .accessibilityLabel("Phát nhạc nền khi tắt màn hình")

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
            .padding(.leading, 4)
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
                .font(.system(size: 16, weight: .medium))
                .frame(width: 36, height: 34)
                .foregroundStyle(disabled ? Color.gray.opacity(0.4) : Color.primary)
        }
        .disabled(disabled)
        .accessibilityLabel(label)
    }

    private func errorOverlay(message: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 40))
                .foregroundStyle(.red)
            Text("Không thể tải YouTube")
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
