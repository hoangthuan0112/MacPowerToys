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
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text("Cần cấp quyền Trợ năng (Accessibility)")
                            .font(.system(size: 12, weight: .medium))
                        Spacer()
                        Text("Cấp quyền")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.orange)
                    }
                    .padding(10)
                    .background(.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
            }

            // Section 1: Bộ gõ Tiếng Việt
            PopoverSectionCard(title: "Bộ gõ Tiếng Việt", systemImage: "keyboard", accent: .blue) {
                PopoverToggleRow(title: "Gõ Tiếng Việt", isOn: $appState.isVietnameseEnabled)
                    .keyboardShortcut("v", modifiers: [.command, .shift])

                Divider()

                PopoverPickerRow(
                    title: "Kiểu gõ",
                    selection: $appState.inputMethod,
                    options: InputMethod.allCases,
                    label: \.displayName
                )

                PopoverPickerRow(
                    title: "Bảng mã",
                    selection: $appState.characterEncoding,
                    options: CharacterEncoding.allCases,
                    label: \.displayName
                )

                Divider()

                PopoverToggleRow(title: "Gõ tắt (Macro)", isOn: $appState.macrosEnabled)
            }

            // Section 2: Chuột
            PopoverSectionCard(title: "Chuột", systemImage: "computermouse.fill", accent: .orange) {
                PopoverToggleRow(title: "Cuộn mượt (Smooth Scroll)", isOn: $appState.smoothScrollingEnabled)
                PopoverToggleRow(title: "Đảo cuộn chuột ngoài", isOn: $appState.reverseMouseScroll)
                PopoverToggleRow(title: "Nút hông (Back / Forward)", isOn: $appState.mouseButtonBackForward)

                Divider()

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Tốc độ cuộn")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(String(format: "%.2fx", appState.mouseScrollSpeed))
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $appState.mouseScrollSpeed, in: 0.25...3.0, step: 0.25)
                        .controlSize(.small)
                }
            }

            // Footer
            HStack {
                Button {
                    openSettings()
                } label: {
                    Label("Cài đặt...", systemImage: "gearshape")
                        .font(.system(size: 12.5))
                }
                .buttonStyle(.plain)
                .keyboardShortcut(",", modifiers: .command)

                Spacer()

                Button("Thoát") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .keyboardShortcut("q", modifiers: .command)
            }
            .padding(.horizontal, 4)
            .padding(.top, 2)
        }
        .padding(12)
        .frame(width: 310)
    }
}

private struct PopoverSectionCard<Content: View>: View {
    let title: String
    let systemImage: String
    let accent: Color
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(accent)
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                content
            }
            .padding(10)
            .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 10))
        }
    }
}

private struct PopoverToggleRow: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 12.5))
            Spacer()
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
    }
}

private struct PopoverPickerRow<Option: Hashable>: View {
    let title: String
    @Binding var selection: Option
    let options: [Option]
    let label: KeyPath<Option, String>

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 12.5))
            Spacer()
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
                HStack(spacing: 6) {
                    Text(selection[keyPath: label])
                        .font(.system(size: 12.5))
                        .foregroundStyle(.primary)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 18, height: 18)
                        .background(.quaternary, in: Circle())
                }
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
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
