# MacPowerToys

Bộ công cụ tiện ích dành cho power user trên macOS (viết bằng Swift 6 / SwiftUI / WidgetKit), kết hợp:

- **Bộ gõ Tiếng Việt (`CGEventTap`)**: Hỗ trợ Telex, VNI, VIQR, Simple Telex, trộn Telex + VNI và tự định nghĩa; gõ tắt (Macro), loại trừ ứng dụng/Terminal tích hợp, Game Mode (`Enter` để chat), tránh lỗi gạch chân/lặp chữ trên Chrome & Electron.
- **Chuột ngoài**: Đảo chiều cuộn độc lập cho chuột ngoài (giữ nguyên Trackpad), cuộn mượt (Smooth Scrolling), tùy chỉnh tốc độ cuộn, gán nút hông chuột (Back/Forward → `Cmd+[` / `Cmd+]`).
- **Đổi phím bàn phím rời (`hidutil`)**: Remap phím ở tầng HID theo từng bàn phím ngoài (`VendorID:ProductID`) mà không ảnh hưởng bàn phím tích hợp của MacBook; hỗ trợ sẵn các preset (Windows → Mac, Caps Lock → Escape/Control, Menu → Fn/Globe).
- **Control Center (`ControlWidget`)**: Nút bật/tắt nhanh Tiếng Việt, chuyển Telex/VNI, và bật/tắt đảo cuộn chuột ngoài ngay trong Control Center của macOS.
- **Đa ngôn ngữ (Tiếng Việt / English)**: Tự động theo ngôn ngữ hệ thống macOS và hỗ trợ chọn ngôn ngữ riêng trong *Cài đặt chung → Ngôn ngữ*.
- **Đồng bộ cộng đồng**: Tự động/thủ công cập nhật danh sách app loại trừ, game và bộ gõ tắt mẫu từ GitHub, hỗ trợ Import/Export JSON.

## Tải về

[![Tải Mac PowerToys cho macOS](https://img.shields.io/badge/T%E1%BA%A3i%20v%E1%BB%81-macOS%2026%2B-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/hoangthuan0112/MacPowerToys/releases/latest/download/MacPowerToys.dmg)

1. Tải **[MacPowerToys.dmg](https://github.com/hoangthuan0112/MacPowerToys/releases/latest/download/MacPowerToys.dmg)** (luôn là bản mới nhất; ghi chú các phiên bản ở [Releases](https://github.com/hoangthuan0112/MacPowerToys/releases)).
2. Mở file, kéo **MacPowerToys** vào **Applications** rồi mở app. App đã được ký Developer ID và Apple notarize nên mở bình thường.
3. Cấp quyền **Trợ năng (Accessibility)** khi app hỏi (*System Settings → Privacy & Security*).

Cần macOS 26 trở lên. App tự kiểm tra và tải bản mới trong nền; khi có bản mới, menu trên thanh menu hiện dòng **Khởi động lại để cập nhật**.

## Cấu trúc thư mục

- `PowerToysCore/` — Swift Package chứa lõi xử lý tiếng Việt, macro, logic cuộn chuột, remap bàn phím, đa ngôn ngữ (`L10n`), và `SharedSettingsStore`.
- `PowerToysApp/` — Ứng dụng Menu Bar macOS: `AppState`, `InputHookManager` (`CGEventTap`), `HIDDeviceMonitor`, `KeyboardRemapManager`, và tài nguyên `en.lproj` / `vi.lproj`. Giao diện SwiftUI native (menu bar và cửa sổ Cài đặt) nằm trong `PowerToysApp/NativeUI/`.
- `PowerToysControlExtension/` — WidgetKit extension cho Control Center (kèm `en.lproj` / `vi.lproj`).
- `Config/` — Cấu hình ký code cục bộ (`Signing.xcconfig`, `Signing.local.xcconfig.example`).
- `community/` — Danh sách app loại trừ, game và macro mẫu do cộng đồng đóng góp.
- `project.base.yml` — Cấu hình `xcodegen` dùng chung (targets, ký code, widget), không gồm giao diện.
- `project.yml` — Thêm giao diện native vào `project.base.yml` để sinh `MacPowerToys.xcodeproj`.

## Build & Chạy thử

```bash
# Chạy unit test cho lõi
cd PowerToysCore && swift test

# Sinh Xcode project và build
cd ..
xcodegen generate
xcodebuild -project MacPowerToys.xcodeproj -scheme MacPowerToys -configuration Debug -derivedDataPath build/DerivedData.noindex build
open build/DerivedData.noindex/Build/Products/Debug/MacPowerToys.app

# Hoặc build mọi bản có trong thư mục này một lần (thêm --pull để pull trước, --release cho Release)
Scripts/build-all.sh
```

Bản Photonix có thêm bản **Mac PowerToys Dev** (`Scripts/dev.sh`) để chạy thử song song với bản đã cài, và quy trình phát hành qua kênh beta (`Scripts/release.sh --beta`, rồi `--promote`); xem `PhotonixEdition/README.md`.

### Số phiên bản

Phiên bản được tự sinh từ git mỗi lần build (`Scripts/set-version.sh`), không cần sửa tay:

- **Version** `MAJOR.MINOR.PATCH`: `MAJOR.MINOR` lấy từ tag `vMAJOR.MINOR` mới nhất, `PATCH` là số commit kể từ tag đó. Chưa có tag thì dùng `MARKETING_VERSION` (`1.0`) trong `project.base.yml` và đếm từ commit đầu tiên.
- **Build** là tổng số commit, luôn tăng.

Muốn lên phiên bản mới thì gắn tag (phải lớn hơn `1.0`, ví dụ `v1.1`):

```bash
git tag v1.1 && git push origin v1.1
```

> **Lưu ý:** Để `CGEventTap` bắt phím & chuột toàn hệ thống, hãy cấp quyền **Accessibility (Trợ năng)** cho `MacPowerToys` trong *System Settings → Privacy & Security → Accessibility*.

> **Giữ quyền Trợ năng qua các lần build:** mặc định app được ký ad-hoc nên mỗi lần build macOS coi là app mới và đòi cấp quyền lại. Để ký bằng chứng chỉ Apple Development của bạn:
>
> ```bash
> cp Config/Signing.local.xcconfig.example Config/Signing.local.xcconfig
> ```
>
> rồi điền Team ID (OU của chứng chỉ trong `security find-identity -v -p codesigning`). File này đã được gitignore.
