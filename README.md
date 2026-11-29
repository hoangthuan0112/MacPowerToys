# MacPowerToys

Bộ công cụ tiện ích dành cho power user trên macOS (viết bằng Swift 6 / SwiftUI / WidgetKit), kết hợp:

- **Bộ gõ Tiếng Việt (`CGEventTap`)**: Hỗ trợ Telex & VNI, gõ tắt (Macro), loại trừ ứng dụng, tránh lỗi gạch chân/lặp chữ trên Chrome & Electron.
- **Cài đặt Chuột ngoài**: Đảo chiều cuộn độc lập cho chuột ngoài (giữ nguyên Trackpad), tùy chỉnh tốc độ cuộn, gán nút hông chuột (Back/Forward → `Cmd+[` / `Cmd+]`).
- **Control Center (`ControlWidget`)**: Nút bật/tắt nhanh Tiếng Việt, chuyển Telex/VNI, và bật/tắt đảo cuộn chuột ngoài ngay trong Control Center của macOS.

## Cấu trúc thư mục

- `PowerToysCore/` — Swift Package chứa lõi xử lý tiếng Việt, macro, logic cuộn chuột, và `SharedSettingsStore`.
- `PowerToysApp/` — Ứng dụng Menu Bar macOS, cửa sổ Cài đặt, và `InputHookManager` (`CGEventTap`).
- `PowerToysControlExtension/` — WidgetKit extension cho Control Center.
- `project.yml` — Cấu hình `xcodegen` để sinh `MacPowerToys.xcodeproj`.

## Build & Chạy thử

```bash
# Chạy unit test cho lõi
cd PowerToysCore && swift test

# Sinh Xcode project và build
cd ..
xcodegen generate
xcodebuild -project MacPowerToys.xcodeproj -scheme MacPowerToys -configuration Debug -derivedDataPath build build
open build/Build/Products/Debug/MacPowerToys.app
```

> **Lưu ý:** Để `CGEventTap` bắt phím & chuột toàn hệ thống, hãy cấp quyền **Accessibility (Trợ năng)** cho `MacPowerToys` trong *System Settings → Privacy & Security → Accessibility*.
