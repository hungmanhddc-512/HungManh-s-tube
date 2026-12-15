import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @ObservedObject var webViewStore: YouTubeWebViewStore
    @Environment(\.dismiss) private var dismiss

    @State private var showClearCacheAlert = false
    @State private var isClearingData = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(isOn: $settings.adBlockEnabled) {
                        Label("Chặn quảng cáo YouTube", systemImage: "shield.checkered")
                    }
                    .tint(.green)

                    Toggle(isOn: $settings.backgroundAudioEnabled) {
                        Label("Phát nhạc nền khi tắt màn hình", systemImage: "headphones")
                    }
                    .tint(.red)

                    Toggle(isOn: $settings.pipEnabled) {
                        Label("Cửa sổ nổi (Picture-in-Picture)", systemImage: "pip.enter")
                    }
                    .tint(.blue)

                    Toggle(isOn: $settings.hideShortsEnabled) {
                        Label("Ẩn YouTube Shorts", systemImage: "eye.slash")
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
                        Label("Tự bỏ qua đoạn tài trợ (SponsorBlock)", systemImage: "forward.end.fill")
                    }
                    .tint(.green)

                    if settings.sponsorBlockEnabled {
                        Toggle("Bỏ qua tự quảng cáo (Self-Promo)", isOn: $settings.sponsorSkipSelfPromo)
                            .tint(.green)
                        Toggle("Bỏ qua kêu gọi Like / Đăng ký", isOn: $settings.sponsorSkipInteraction)
                            .tint(.green)
                        Toggle("Bỏ qua đoạn mở đầu & kết thúc", isOn: $settings.sponsorSkipIntroOutro)
                            .tint(.green)
                    }
                } header: {
                    Text("SponsorBlock")
                } footer: {
                    Text("Sử dụng cơ sở dữ liệu cộng đồng SponsorBlock (ẩn danh qua mã băm SHA-256) để tự động tua qua quảng cáo lồng trong video.")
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
                    Text("Xóa cookie, bộ nhớ đệm, cache SponsorBlock và đăng xuất khỏi tài khoản Google trong Hung Manh's Tube.")
                }

                Section("Thông tin") {
                    HStack {
                        Text("Ứng dụng")
                        Spacer()
                        Text("Hung Manh's Tube")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Phiên bản")
                        Spacer()
                        Text("1.0.0")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Hung Manh's Tube")
            .navigationBarTitleDisplayMode(.inline)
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
