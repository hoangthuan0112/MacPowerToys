import SwiftUI
import PowerToysCore

@main
struct PowerToysApp: App {
    @StateObject private var appState = AppState()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        MenuBarExtra {
            Toggle("Gõ Tiếng Việt", isOn: $appState.isVietnameseEnabled)
                .keyboardShortcut("v", modifiers: [.command, .shift])

            Divider()

            Picker("Kiểu gõ", selection: $appState.inputMethod) {
                ForEach(InputMethod.allCases, id: \.self) { method in
                    Text(method.displayName).tag(method)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()

            Divider()

            Picker("Bảng mã", selection: $appState.characterEncoding) {
                ForEach(CharacterEncoding.allCases, id: \.self) { encoding in
                    Text(encoding.displayName).tag(encoding)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()

            Divider()

            Toggle("Gõ tắt (Macro)", isOn: $appState.macrosEnabled)

            Divider()

            Toggle("Đảo cuộn chuột ngoài", isOn: $appState.reverseMouseScroll)
            Toggle("Nút hông chuột (Back/Forward)", isOn: $appState.mouseButtonBackForward)

            if !appState.hasAccessibilityPermission {
                Divider()
                Button("⚠️ Cấp quyền Trợ năng (Accessibility)...") {
                    appState.refreshAccessibilityAndHook(prompt: true)
                }
            }

            Divider()

            Button("Cài đặt MacPowerToys...") {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "settings")
            }
            .keyboardShortcut(",", modifiers: .command)

            Button("Thoát MacPowerToys") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: .command)
        } label: {
            Image(nsImage: MenuBarBadgeIcon.make(isVietnamese: appState.isVietnameseEnabled))
                .accessibilityLabel(appState.isVietnameseEnabled ? "MacPowerToys: Tiếng Việt" : "MacPowerToys: Tiếng Anh")
        }

        Window("Cài đặt MacPowerToys", id: "settings") {
            SettingsView(appState: appState)
        }
        .windowResizability(.contentSize)
    }
}

private enum MenuBarBadgeIcon {
    static func make(isVietnamese: Bool) -> NSImage {
        let size = NSSize(width: 20, height: 15)
        let image = NSImage(size: size, flipped: false) { rect in
            let badgeRect = rect.insetBy(dx: 0.75, dy: 0.75)
            let path = NSBezierPath(roundedRect: badgeRect, xRadius: 3.2, yRadius: 3.2)

            let letter = (isVietnamese ? "V" : "E") as NSString
            let font = NSFont.systemFont(ofSize: 10.5, weight: .semibold)

            if isVietnamese {
                NSColor.black.setFill()
                path.fill()

                let attrs: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: NSColor.black
                ]
                let textSize = letter.size(withAttributes: attrs)
                let textOrigin = NSPoint(
                    x: (rect.width - textSize.width) / 2,
                    y: (rect.height - textSize.height) / 2 - 0.5
                )
                NSGraphicsContext.current?.compositingOperation = .destinationOut
                letter.draw(at: textOrigin, withAttributes: attrs)
                NSGraphicsContext.current?.compositingOperation = .sourceOver
            } else {
                NSColor.black.setStroke()
                path.lineWidth = 1.25
                path.stroke()

                let attrs: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: NSColor.black
                ]
                let textSize = letter.size(withAttributes: attrs)
                let textOrigin = NSPoint(
                    x: (rect.width - textSize.width) / 2,
                    y: (rect.height - textSize.height) / 2 - 0.5
                )
                letter.draw(at: textOrigin, withAttributes: attrs)
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
