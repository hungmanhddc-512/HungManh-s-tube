# Hùng Mạnh's Tube — Xem YouTube không quảng cáo cho iPhone (v1.1.0)

Ứng dụng iOS Native viết bằng **SwiftUI + WebKit** dành cho iPhone (iOS 16.0+), hiển thị trên màn hình chính với tên **Hùng Mạnh's Tube**, tối ưu mượt mà ngay từ lúc khởi động và mở video, đóng gói duy nhất **Tiếng Việt**, tích hợp chặn quảng cáo không hiện nút bỏ qua, hẹn giờ tắt ứng dụng, phát nhạc nền khi tắt màn hình, cửa sổ nổi (PiP), ẩn Shorts và SponsorBlock.

## Tính năng đã tích hợp

- **Tối ưu khởi động & mở video mượt mà**:
  - Tra cứu bộ quy tắc `WKContentRuleList` đã biên dịch sẵn từ bộ nhớ đệm thay vì biên dịch lại mỗi lần mở app.
  - Bật `WKWebView.isOpaque = true` + `underPageBackgroundColor` nền tối, loại bỏ hiện tượng giật khung hình khi cuộn 60/120Hz.
  - Tối ưu bộ lọc JSON (bỏ qua cây dữ liệu lớn không chứa quảng cáo như `streamingData`/`storyboards`/`thumbnails`, không re-stringify khi không có quảng cáo) và loại bỏ toàn bộ `MutationObserver` toàn trang gây reflow/khựng máy.
  - Sửa lỗi cấu hình `AVAudioSession` để âm thanh nền & PiP ổn định ngay từ lúc mở app.
- **Chặn quảng cáo triệt để (không đòi bỏ qua quảng cáo)**:
  - Chặn ở tầng mạng (`WKContentRuleList` v2), lọc trực tiếp `ytInitialPlayerResponse`, `ytInitialData`, `JSON.parse`, `fetch` và `XHR` (bao gồm cả `/watch?v=...&pbj=1` trên YouTube Mobile).
  - Tiêm CSS ẩn quảng cáo, banner, hộp thoại nhắc nâng cấp và toàn bộ giao diện nút *"Bỏ qua quảng cáo"* ngay từ `DocumentStart`.
  - Cơ chế dự phòng phản hồi tức thì theo sự kiện player & `<video>` nếu có quảng cáo máy chủ lọt lưới.
- **Hẹn giờ tắt ứng dụng (Sleep Timer)**:
  - Nút hẹn giờ nhanh ngay trên thanh điều khiển dưới cùng (hiển thị đếm ngược trực tiếp khi đang bật).
  - Hỗ trợ chọn nhanh (`5p`, `10p`, `15p`, `30p`, `45p`, `60p`, `90p`, `120p`), tùy chỉnh số phút (1–300 phút) hoặc **Hết video hiện tại**.
  - Tùy chọn **Dừng phát & tắt ứng dụng** hoặc **Chỉ dừng phát**, kèm **giảm dần âm lượng 5 giây cuối** êm dịu, hoạt động ổn định cả khi đã khóa màn hình.
- **Tối ưu 1 gói ngôn ngữ duy nhất — Tiếng Việt**:
  - `CFBundleDevelopmentRegion = vi`, `CFBundleLocalizations = [vi]`, `knownRegions = (vi)`, ép giao diện SwiftUI & YouTube (`hl=vi&gl=VN` + `Accept-Language: vi-VN`) hoàn toàn bằng Tiếng Việt và loại bỏ các gói `.lproj` thừa khi đóng gói `.ipa`.
- **Phát nhạc nền khi tắt màn hình (Background Audio)** & **Cửa sổ nổi (PiP)**:
  - Giữ phát liên tục khi khóa màn hình hoặc chuyển app, điều khiển Play/Pause ngay từ Màn hình khóa & AirPods, tự bỏ qua hộp thoại *"Tiếp tục xem?"*.
  - Nút bật/tắt PiP nhanh ngay trên thanh công cụ dưới cùng.
- **Ẩn YouTube Shorts** & **SponsorBlock**:
  - Tự động ẩn kệ Shorts & tab Shorts, tự động tua qua đoạn tài trợ theo sự kiện `timeupdate` nhẹ nhàng.

---

## Cách tạo file `.ipa` tự động (GitHub Actions + Sideloadly / AltStore)

1. Đẩy mã nguồn lên nhánh `main` của repository GitHub.
2. Vào tab **Actions** trên GitHub → chọn workflow **Build Hung Manh's Tube IPA** (tự chạy khi push hoặc bấm **Run workflow**).
3. Sau 2–3 phút, tải file **`HungManhsTube-unsigned.ipa`** từ trang **Releases** hoặc mục Artifacts **HungManhsTube-IPA**.
4. Dùng **Sideloadly** hoặc **AltStore / SideStore** để ký và cài file `.ipa` lên iPhone.

---

## Cấu trúc thư mục

```text
HungManhsTube/
├── HungManhsTube.xcodeproj/                  # Xcode project (chỉ Tiếng Việt) & shared scheme
├── HungManhsTube/
│   ├── HungManhsTubeApp.swift                # Điểm khởi chạy app, locale vi_VN & vòng đời audio
│   ├── Info.plist                            # CFBundleDisplayName = "Hùng Mạnh's Tube", ngôn ngữ vi
│   ├── Models/
│   │   └── AppSettings.swift                 # Cài đặt AdBlock, Nền, PiP, Shorts, Hẹn giờ & SponsorBlock
│   ├── Services/
│   │   ├── AudioSessionManager.swift         # Quản lý AVAudioSession (.playback chuẩn iOS)
│   │   ├── AdBlockRules.swift                # Bộ quy tắc WKContentRuleList v2 (cache tải nhanh)
│   │   ├── SleepTimerManager.swift           # Bộ đếm hẹn giờ tắt ứng dụng & fade-out âm lượng
│   │   ├── SponsorBlockService.swift         # Gọi SponsorBlock API (SHA-256 hash-prefix) + cache
│   │   └── YouTubeScripts.swift              # Script tối ưu AdBlock, Nền, PiP, Hẹn giờ & SponsorBlock
│   ├── WebView/
│   │   └── YouTubeWebView.swift              # WKWebView tối ưu mượt, cầu nối PiP/Hẹn giờ/SponsorBlock
│   ├── Views/
│   │   ├── ContentView.swift                 # Màn hình chính, thanh điều khiển tách lớp chống lag
│   │   ├── SleepTimerView.swift              # Giao diện chọn hẹn giờ tắt ứng dụng
│   │   └── SettingsView.swift                # Màn hình cài đặt Tiếng Việt
│   └── Assets.xcassets/                      # AppIcon 1024x1024 & màu chủ đạo
├── .github/workflows/build-ipa.yml           # Tự động build file .ipa (chỉ giữ gói vi.lproj)
└── project.yml                               # Cấu hình XcodeGen đồng bộ
```
