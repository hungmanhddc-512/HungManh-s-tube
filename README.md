# Thanh Phong Vu — Xem YouTube không quảng cáo cho iPhone

Ứng dụng iOS Native viết bằng **SwiftUI + WebKit** dành cho iPhone (iOS 16.0+), hiển thị trên màn hình chính với tên **Thanh Phong Vu**, tích hợp đầy đủ chặn quảng cáo, phát nhạc nền, cửa sổ nổi (PiP), ẩn Shorts và SponsorBlock.

## Tính năng đã tích hợp

- **Chặn quảng cáo 3 lớp**:
  1. **WebKit Content Blocker (`WKContentRuleList`)**: Chặn trực tiếp domain & API quảng cáo (`doubleclick.net`, `googlesyndication.com`, `/pagead/`, `/youtubei/v1/player/ad_break`, `/api/stats/ads`...) ngay ở tầng mạng.
  2. **Lọc dữ liệu Player & Feed**: Loại bỏ `adPlacements`, `playerAds`, `adSlots` và bài quảng cáo khỏi `ytInitialPlayerResponse`, `ytInitialData`, `fetch` và `XHR`.
  3. **Ẩn banner & bỏ qua dự phòng**: CSS ẩn banner/companion ads và tự động tua qua nếu có quảng cáo lọt lưới.
- **Phát nhạc nền khi tắt màn hình (Background Audio)**:
  - Bật `UIBackgroundModes = audio` và `AVAudioSession (.playback)`.
  - Giữ phát liên tục khi khóa màn hình hoặc chuyển app, điều khiển Play/Pause ngay từ Màn hình khóa & AirPods, tự bỏ qua hộp thoại *"Tiếp tục xem?"*.
- **Xem cửa sổ nổi (Picture-in-Picture / PiP)**:
  - Nút bật/tắt PiP nhanh ngay trên thanh công cụ dưới cùng, tự mở khóa thuộc tính `disablePictureInPicture` trên trình phát YouTube.
- **Ẩn YouTube Shorts**:
  - Xóa kệ Shorts, mục Shorts khỏi dữ liệu feed và ẩn tab Shorts trên thanh điều hướng dưới (có thể bật/tắt trong Cài đặt).
- **SponsorBlock (Tự bỏ qua đoạn tài trợ trong video)**:
  - Gọi API cộng đồng SponsorBlock ẩn danh qua mã băm SHA-256 trực tiếp từ tầng Swift native (không bị CSP của YouTube chặn).
  - Tự động tua qua đoạn tài trợ, tự quảng cáo, kêu gọi Like/Đăng ký, hoặc Intro/Outro (tùy chọn từng mục trong Cài đặt) kèm thông báo gọn nhẹ trên video.
- **Đăng nhập tài khoản Google**: Hỗ trợ đăng nhập trực tiếp trong app để đồng bộ kênh đăng ký và danh sách phát.

---

## Cách cài lên iPhone

### Cách 1: Cài trực tiếp bằng Xcode (dùng Apple ID miễn phí)

1. Cài **Xcode** từ App Store trên máy Mac.
2. Mở file `HungManhsTube.xcodeproj`.
3. Chọn target **HungManhsTube** → tab **Signing & Capabilities**:
   - Chọn **Team** là Apple ID cá nhân của bạn.
   - Đổi **Bundle Identifier** thành tên duy nhất (ví dụ: `com.hungmanh.tube`).
4. Cắm iPhone vào máy Mac, chọn iPhone ở thanh trên cùng và bấm **Run (⌘R)**.
5. Trên iPhone: vào **Cài đặt → Cài đặt chung → Quản lý VPN & Thiết bị** → chọn tài khoản Apple ID → bấm **Tin cậy (Trust)**.
   *(Nếu iPhone dùng iOS 16+, bật thêm **Chế độ nhà phát triển / Developer Mode** trong **Cài đặt → Quyền riêng tư & Bảo mật**).*

### Cách 2: Tạo file `.ipa` tự động không cần cài Xcode (GitHub Actions + Sideloadly / AltStore)

1. Đẩy thư mục `HungManhsTube` lên repository GitHub của bạn (Public hoặc Private).
2. Vào tab **Actions** trên GitHub → chọn workflow **Build Thanh Phong Vu IPA** → bấm **Run workflow**.
3. Sau 2–3 phút, tải file **`ThanhPhongVu-unsigned.ipa`** từ trang **Releases** hoặc mục Artifacts **ThanhPhongVu-IPA**.
4. Dùng **Sideloadly** hoặc **AltStore / SideStore** để ký và cài file `.ipa` lên iPhone.

---

## Cấu trúc thư mục

```text
HungManhsTube/
├── HungManhsTube.xcodeproj/                  # Xcode project & shared scheme
├── HungManhsTube/
│   ├── HungManhsTubeApp.swift                # Điểm khởi chạy app & vòng đời audio
│   ├── Info.plist                            # CFBundleDisplayName = "Hung Manh's Tube", audio background
│   ├── Models/
│   │   └── AppSettings.swift                 # Cài đặt AdBlock, Nền, PiP, Shorts, SponsorBlock & thống kê
│   ├── Services/
│   │   ├── AudioSessionManager.swift         # Quản lý AVAudioSession & ngắt âm thanh
│   │   ├── AdBlockRules.swift                # Bộ quy tắc WKContentRuleList chặn quảng cáo
│   │   ├── SponsorBlockService.swift         # Gọi SponsorBlock API (SHA-256 hash-prefix) + cache
│   │   └── YouTubeScripts.swift              # Script AdBlock, Nền, PiP, Ẩn Shorts, SponsorBlock
│   ├── WebView/
│   │   └── YouTubeWebView.swift              # WKWebView, cầu nối SponsorBlock/PiP, remote controls
│   ├── Views/
│   │   ├── ContentView.swift                 # Màn hình chính, thanh điều khiển PiP/Nền/AdBlock & toast
│   │   └── SettingsView.swift                # Màn hình cài đặt Hung Manh's Tube
│   └── Assets.xcassets/                      # AppIcon 1024x1024 & màu chủ đạo
├── .github/workflows/build-ipa.yml           # Tự động build file .ipa qua GitHub Actions
└── project.yml                               # Cấu hình tùy chọn cho XcodeGen
```
