import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @ObservedObject var webViewStore: YouTubeWebViewStore
    @ObservedObject var sleepTimer: SleepTimerManager
    var onOpenSleepTimer: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss

    @State private var showClearCacheAlert = false
    @State private var isClearingData = false

    init(
        webViewStore: YouTubeWebViewStore,
        sleepTimer: SleepTimerManager,
        onOpenSleepTimer: (() -> Void)? = nil
    ) {
        self._webViewStore = ObservedObject(wrappedValue: webViewStore)
        self._sleepTimer = ObservedObject(wrappedValue: sleepTimer)
        self.onOpenSleepTimer = onOpenSleepTimer
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button {
                        onOpenSleepTimer?()
                    } label: {
                        HStack {
                            Label("Hẹn giờ tắt ứng dụng", systemImage: "moon.zzz.fill")
                                .foregroundStyle(.primary)
                            Spacer()
                            Text(sleepTimer.statusDescription)
                                .font(.subheadline)
                                .foregroundStyle(sleepTimer.isActive ? .orange : .secondary)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .buttonStyle(.plain)

                    Picker("Khi hết giờ", selection: Binding(
                        get: { settings.sleepTimerEndAction },
                        set: { settings.sleepTimerEndAction = $0 }
                    )) {
                        ForEach(SleepTimerEndAction.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }

                    Toggle(isOn: $settings.sleepTimerFadeOutAudio) {
                        Label("Giảm dần âm lượng 5 giây cuối", systemImage: "speaker.wave.2")
                    }
                    .tint(.orange)
                } header: {
                    Text("Hẹn giờ tắt")
                } footer: {
                    Text("Tự động dừng phát và tắt ứng dụng khi hết giờ, hoạt động ngay cả khi đã tắt màn hình.")
                }

                Section {
                    Toggle(isOn: $settings.adBlockEnabled) {
                        Label("Chặn quảng cáo", systemImage: "shield.checkered")
                    }
                    .tint(.green)

                    Toggle(isOn: $settings.backgroundAudioEnabled) {
                        #if os(macOS)
                        Label("Phát nhạc nền khi ẩn cửa sổ", systemImage: "headphones")
                        #else
                        Label("Phát nhạc nền khi tắt màn hình", systemImage: "headphones")
                        #endif
                    }
                    .tint(.red)

                    Toggle(isOn: $settings.pipEnabled) {
                        Label("Cửa sổ nổi (PiP)", systemImage: "pip.enter")
                    }
                    .tint(.blue)

                    Toggle(isOn: $settings.hideShortsEnabled) {
                        Label("Ẩn video ngắn (Shorts)", systemImage: "eye.slash")
                    }
                    .tint(.orange)

                    Toggle(isOn: $settings.autoDismissContinueWatching) {
                        Label("Tự bỏ qua hộp thoại 'Tiếp tục xem?'", systemImage: "play.circle")
                    }
                    .tint(.red)
                } header: {
                    Text("Tính năng chính")
                } footer: {
                    Text("Khi thay đổi các tùy chọn trên, trang hiện tại sẽ tự tải lại để áp dụng ngay.")
                }

                Section {
                    Toggle(isOn: $settings.sponsorBlockEnabled) {
                        Label("Tự bỏ qua đoạn tài trợ", systemImage: "forward.end.fill")
                    }
                    .tint(.green)

                    if settings.sponsorBlockEnabled {
                        Toggle("Bỏ qua tự quảng cáo", isOn: $settings.sponsorSkipSelfPromo)
                            .tint(.green)
                        Toggle("Bỏ qua kêu gọi thích / đăng ký", isOn: $settings.sponsorSkipInteraction)
                            .tint(.green)
                        Toggle("Bỏ qua đoạn mở đầu & kết thúc", isOn: $settings.sponsorSkipIntroOutro)
                            .tint(.green)
                    }
                } header: {
                    Text("Bỏ qua tài trợ (SponsorBlock)")
                } footer: {
                    Text("Sử dụng dữ liệu cộng đồng ẩn danh (SHA-256) để tự động tua qua quảng cáo lồng trong video.")
                }

                Section("Thống kê chặn") {
                    HStack {
                        Text("Quảng cáo đã chặn (phiên / tổng)")
                        Spacer()
                        Text("\(settings.sessionBlockedAds) / \(settings.totalBlockedAds)")
                            .monospacedDigit()
                            .foregroundStyle(.green)
                            .fontWeight(.semibold)
                    }
                    HStack {
                        Text("Đoạn tài trợ đã tua (phiên / tổng)")
                        Spacer()
                        Text("\(settings.sessionSkippedSponsors) / \(settings.totalSkippedSponsors)")
                            .monospacedDigit()
                            .foregroundStyle(.blue)
                            .fontWeight(.semibold)
                    }
                    Button("Đặt lại bộ đếm", role: .destructive) {
                        settings.resetStats()
                    }
                }

                Section("Giao diện") {
                    Picker("Chế độ màu", selection: Binding(
                        get: { settings.colorSchemePreference },
                        set: { settings.colorSchemePreference = $0 }
                    )) {
                        ForEach(ColorSchemePreference.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                }

                Section {
                    Button(role: .destructive) {
                        showClearCacheAlert = true
                    } label: {
                        HStack {
                            Label("Xóa dữ liệu web & đăng xuất", systemImage: "trash")
                            if isClearingData {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }
                    .disabled(isClearingData)
                } header: {
                    Text("Dữ liệu duyệt web")
                } footer: {
                    Text("Xóa cookie, bộ nhớ đệm, cache tài trợ và đăng xuất khỏi tài khoản Google trong Hùng Mạnh's Tube.")
                }

                Section("Thông tin") {
                    HStack {
                        Text("Ứng dụng")
                        Spacer()
                        Text("Hùng Mạnh's Tube")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Ngôn ngữ")
                        Spacer()
                        Text("Tiếng Việt")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Phiên bản")
                        Spacer()
                        Text("1.2.0")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            #if os(macOS)
            .formStyle(.grouped)
            #endif
            .navigationTitle("Hùng Mạnh's Tube")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") {
                        dismiss()
                    }
                }
            }
            .alert("Xóa dữ liệu web?", isPresented: $showClearCacheAlert) {
                Button("Hủy", role: .cancel) {}
                Button("Xóa", role: .destructive) {
                    isClearingData = true
                    Task {
                        await webViewStore.clearWebData()
                        isClearingData = false
                        dismiss()
                    }
                }
            } message: {
                Text("Thao tác này sẽ đăng xuất tài khoản Google và xóa toàn bộ bộ nhớ đệm trong ứng dụng.")
            }
        }
    }
}
