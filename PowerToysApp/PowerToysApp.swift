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
        VStack(spacing: 10) {
            if !appState.hasAccessibilityPermission {
                Button {
                    appState.refreshAccessibilityAndHook(prompt: true)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Cần cấp quyền Trợ năng")
                                .font(.system(size: 12.5, weight: .semibold))
                            Text("Bấm để mở System Settings")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(.orange.opacity(0.16), in: RoundedRectangle(cornerRadius: 18))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .strokeBorder(.orange.opacity(0.35), lineWidth: 0.75)
                    )
                }
                .buttonStyle(.plain)
            }

            // Row 1: Bộ gõ Việt + Gõ tắt (2-column capsules like Wi-Fi / Bluetooth)
            HStack(spacing: 10) {
                ControlCapsuleTile(
                    title: "Bộ gõ Việt",
                    subtitle: appState.isVietnameseEnabled ? "Đang bật" : "Đang tắt",
                    systemImage: "character.textbox",
                    activeColor: .blue,
                    isOn: appState.isVietnameseEnabled
                ) {
                    appState.isVietnameseEnabled.toggle()
                }
                .keyboardShortcut("v", modifiers: [.command, .shift])

                ControlCapsuleTile(
                    title: "Gõ tắt",
                    subtitle: appState.macrosEnabled ? "Macro: Bật" : "Macro: Tắt",
                    systemImage: "text.badge.plus",
                    activeColor: .purple,
                    isOn: appState.macrosEnabled
                ) {
                    appState.macrosEnabled.toggle()
                }
            }

            // Row 2: Kiểu gõ + Bảng mã (2-column menu capsules)
            HStack(spacing: 10) {
                ControlMenuTile(
                    title: "Kiểu gõ",
                    value: appState.inputMethod.displayName,
                    systemImage: "keyboard",
                    tint: .blue,
                    selection: $appState.inputMethod,
                    options: InputMethod.allCases,
                    label: \.displayName
                )

                ControlMenuTile(
                    title: "Bảng mã",
                    value: appState.characterEncoding.displayName,
                    systemImage: "textformat.abc",
                    tint: .indigo,
                    selection: $appState.characterEncoding,
                    options: CharacterEncoding.allCases,
                    label: \.displayName
                )
            }

            // Row 3: Chuột & Game Mode (4 compact tiles)
            HStack(spacing: 8) {
                ControlCompactTile(
                    title: "Cuộn mượt",
                    systemImage: "computermouse.fill",
                    activeColor: .orange,
                    isOn: appState.smoothScrollingEnabled
                ) {
                    appState.smoothScrollingEnabled.toggle()
                }

                ControlCompactTile(
                    title: "Đảo cuộn",
                    systemImage: "arrow.up.arrow.down",
                    activeColor: .orange,
                    isOn: appState.reverseMouseScroll
                ) {
                    appState.reverseMouseScroll.toggle()
                }

                ControlCompactTile(
                    title: "Nút hông",
                    systemImage: "arrow.left.arrow.right",
                    activeColor: .orange,
                    isOn: appState.mouseButtonBackForward
                ) {
                    appState.mouseButtonBackForward.toggle()
                }

                ControlCompactTile(
                    title: "Game",
                    systemImage: "gamecontroller.fill",
                    activeColor: .pink,
                    isOn: appState.gameModeEnabled
                ) {
                    appState.gameModeEnabled.toggle()
                }
            }

            // Row 4: Full-width Slider pill like Display / Sound
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Tốc độ cuộn chuột")
                        .font(.system(size: 12, weight: .semibold))
                    Spacer()
                    Text(String(format: "%.2fx", appState.mouseScrollSpeed))
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 8) {
                    Image(systemName: "tortoise.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Slider(value: $appState.mouseScrollSpeed, in: 0.25...3.0, step: 0.25)
                        .controlSize(.small)
                    Image(systemName: "hare.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(.white.opacity(0.14), lineWidth: 0.75)
            )

            // Footer pills like "Edit Controls"
            HStack(spacing: 10) {
                Button {
                    openSettings()
                } label: {
                    Label("Cài đặt...", systemImage: "gearshape")
                        .font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(.regularMaterial, in: Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(.white.opacity(0.14), lineWidth: 0.75)
                        )
                }
                .buttonStyle(.plain)
                .keyboardShortcut(",", modifiers: .command)

                Button {
                    NSApplication.shared.terminate(nil)
                } label: {
                    Text("Thoát")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(.regularMaterial, in: Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(.white.opacity(0.14), lineWidth: 0.75)
                        )
                }
                .buttonStyle(.plain)
                .keyboardShortcut("q", modifiers: .command)
            }
            .padding(.top, 2)
        }
        .padding(14)
        .frame(width: 344)
        .presentationBackground(.clear)
        .background(TransparentPopoverWindowModifier())
    }
}

private struct TransparentPopoverWindowModifier: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                window.isOpaque = false
                window.backgroundColor = .clear
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            if let window = nsView.window {
                window.isOpaque = false
                window.backgroundColor = .clear
            }
        }
    }
}

private struct ControlCapsuleTile: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let activeColor: Color
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(isOn ? activeColor : Color.primary.opacity(0.12))
                        .frame(width: 30, height: 30)
                    Image(systemName: systemImage)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isOn ? .white : .secondary)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity)
            .background(Color.white.opacity(0.08), in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(.white.opacity(isOn ? 0.24 : 0.14), lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct ControlMenuTile<Option: Hashable>: View {
    let title: String
    let value: String
    let systemImage: String
    let tint: Color
    @Binding var selection: Option
    let options: [Option]
    let label: KeyPath<Option, String>

    var body: some View {
        ZStack {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(tint.opacity(0.24))
                        .frame(width: 28, height: 28)
                    Image(systemName: systemImage)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tint)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Text(value)
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(Color.white.opacity(0.08), in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(.white.opacity(0.14), lineWidth: 0.75)
            )

            Menu {
                ForEach(options, id: \.self) { option in
                    Button {
                        selection = option
                    } label: {
                        HStack {
                            Text(option[keyPath: label])
                            if option == selection {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                Color.clear
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .opacity(0.02)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 46)
    }
}

private struct ControlCompactTile: View {
    let title: String
    let systemImage: String
    let activeColor: Color
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(isOn ? activeColor : Color.primary.opacity(0.12))
                        .frame(width: 30, height: 30)
                    Image(systemName: systemImage)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isOn ? .white : .secondary)
                }
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isOn ? .primary : .secondary)
                    .lineLimit(1)
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(.white.opacity(isOn ? 0.22 : 0.12), lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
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
