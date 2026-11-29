import SwiftUI
import PowerToysCore

@main
struct PowerToysApp: App {
    @StateObject private var appState = AppState()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        MenuBarExtra {
            MenuBarPopoverView(appState: appState) {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "settings")
            }
        } label: {
            Image(nsImage: MenuBarBadgeIcon.make(isVietnamese: appState.isVietnameseEnabled))
                .accessibilityLabel(appState.isVietnameseEnabled ? "MacPowerToys: Tiếng Việt" : "MacPowerToys: Tiếng Anh")
        }
        .menuBarExtraStyle(.window)

        Window("Cài đặt MacPowerToys", id: "settings") {
            SettingsView(appState: appState)
        }
        .windowResizability(.contentSize)
    }
}

private struct MenuBarPopoverView: View {
    @ObservedObject var appState: AppState
    let openSettings: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Form {
                if !appState.hasAccessibilityPermission {
                    Section {
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text("Cần cấp quyền Trợ năng")
                            Spacer()
                            Button("Cấp quyền...") {
                                appState.refreshAccessibilityAndHook(prompt: true)
                            }
                        }
                    }
                }

                Section {
                    Toggle("Gõ Tiếng Việt", isOn: $appState.isVietnameseEnabled)
                        .keyboardShortcut("v", modifiers: [.command, .shift])

                    Picker("Kiểu gõ", selection: $appState.inputMethod) {
                        ForEach(InputMethod.allCases, id: \.self) { method in
                            Text(method.displayName).tag(method)
                        }
                    }

                    Picker("Bảng mã", selection: $appState.characterEncoding) {
                        ForEach(CharacterEncoding.allCases, id: \.self) { encoding in
                            Text(encoding.displayName).tag(encoding)
                        }
                    }

                    Toggle("Gõ tắt (Macro)", isOn: $appState.macrosEnabled)
                    Toggle("Game Mode (Enter để chat)", isOn: $appState.gameModeEnabled)
                } header: {
                    Label("Bộ gõ Tiếng Việt", systemImage: "keyboard")
                }

                Section {
                    Toggle("Cuộn mượt (Smooth Scroll)", isOn: $appState.smoothScrollingEnabled)
                    Toggle("Đảo cuộn chuột ngoài", isOn: $appState.reverseMouseScroll)
                    Toggle("Nút hông (Back / Forward)", isOn: $appState.mouseButtonBackForward)

                    HStack {
                        Text("Tốc độ cuộn")
                        Spacer()
                        Text(String(format: "%.2fx", appState.mouseScrollSpeed))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                        Slider(value: $appState.mouseScrollSpeed, in: 0.25...3.0, step: 0.25)
                            .frame(width: 110)
                    }
                } header: {
                    Label("Chuột", systemImage: "computermouse.fill")
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)

            Divider()

            HStack {
                Button {
                    openSettings()
                } label: {
                    Label("Cài đặt...", systemImage: "gearshape")
                }
                .buttonStyle(.plain)
                .keyboardShortcut(",", modifiers: .command)

                Spacer()

                Button("Thoát") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .keyboardShortcut("q", modifiers: .command)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .frame(width: 350, height: appState.hasAccessibilityPermission ? 480 : 540)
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
