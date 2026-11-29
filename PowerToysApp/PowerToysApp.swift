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
        VStack(alignment: .leading, spacing: 0) {
            if !appState.hasAccessibilityPermission {
                MenuPopoverHoverRow {
                    appState.refreshAccessibilityAndHook(prompt: true)
                } content: {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text("Cần cấp quyền Trợ năng...")
                            .font(.system(size: 13, weight: .medium))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.top, 6)

                Divider()
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
            }

            // Header: like "Wi-Fi" + Switch
            HStack {
                Text("Bộ gõ Tiếng Việt")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Toggle("", isOn: $appState.isVietnameseEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .keyboardShortcut("v", modifiers: [.command, .shift])
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()
                .padding(.horizontal, 12)

            // Section 1: Bộ gõ
            VStack(alignment: .leading, spacing: 2) {
                Text("Tùy chọn bộ gõ")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 14)
                    .padding(.top, 8)
                    .padding(.bottom, 2)

                MenuPopoverPickerRow(
                    title: "Kiểu gõ",
                    systemImage: "keyboard",
                    tint: .blue,
                    selection: $appState.inputMethod,
                    options: InputMethod.allCases,
                    label: \.displayName
                )

                MenuPopoverPickerRow(
                    title: "Bảng mã",
                    systemImage: "textformat.abc",
                    tint: .indigo,
                    selection: $appState.characterEncoding,
                    options: CharacterEncoding.allCases,
                    label: \.displayName
                )

                MenuPopoverToggleRow(
                    title: "Gõ tắt (Macro)",
                    systemImage: "text.badge.plus",
                    tint: .purple,
                    isOn: $appState.macrosEnabled
                )

                MenuPopoverToggleRow(
                    title: "Game Mode (Enter để chat)",
                    systemImage: "gamecontroller.fill",
                    tint: .pink,
                    isOn: $appState.gameModeEnabled
                )
            }
            .padding(.bottom, 6)

            Divider()
                .padding(.horizontal, 12)

            // Section 2: Chuột
            VStack(alignment: .leading, spacing: 2) {
                Text("Chuột ngoài")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 14)
                    .padding(.top, 8)
                    .padding(.bottom, 2)

                MenuPopoverToggleRow(
                    title: "Cuộn mượt (Smooth Scroll)",
                    systemImage: "computermouse.fill",
                    tint: .orange,
                    isOn: $appState.smoothScrollingEnabled
                )

                MenuPopoverToggleRow(
                    title: "Đảo cuộn chuột ngoài",
                    systemImage: "arrow.up.arrow.down",
                    tint: .orange,
                    isOn: $appState.reverseMouseScroll
                )

                MenuPopoverToggleRow(
                    title: "Nút hông (Back / Forward)",
                    systemImage: "arrow.left.arrow.right",
                    tint: .orange,
                    isOn: $appState.mouseButtonBackForward
                )

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Tốc độ cuộn")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(String(format: "%.2fx", appState.mouseScrollSpeed))
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $appState.mouseScrollSpeed, in: 0.25...3.0, step: 0.25)
                        .controlSize(.small)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
            }
            .padding(.bottom, 4)

            Divider()
                .padding(.horizontal, 12)

            // Footer: like "Wi-Fi Settings..."
            VStack(spacing: 2) {
                MenuPopoverHoverRow {
                    openSettings()
                } content: {
                    HStack {
                        Text("Cài đặt MacPowerToys...")
                            .font(.system(size: 13))
                        Spacer()
                        Text("⌘,")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
                .keyboardShortcut(",", modifiers: .command)

                MenuPopoverHoverRow {
                    NSApplication.shared.terminate(nil)
                } content: {
                    HStack {
                        Text("Thoát MacPowerToys")
                            .font(.system(size: 13))
                        Spacer()
                        Text("⌘Q")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
                .keyboardShortcut("q", modifiers: .command)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(width: 300)
    }
}

private struct MenuPopoverToggleRow: View {
    let title: String
    let systemImage: String
    let tint: Color
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(isOn ? Color.accentColor : Color.primary.opacity(0.10))
                    .frame(width: 24, height: 24)
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isOn ? .white : .secondary)
            }

            Text(title)
                .font(.system(size: 13))

            Spacer()

            Toggle("", isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 5)
    }
}

private struct MenuPopoverPickerRow<Option: Hashable>: View {
    let title: String
    let systemImage: String
    let tint: Color
    @Binding var selection: Option
    let options: [Option]
    let label: KeyPath<Option, String>

    @State private var isHovered = false

    var body: some View {
        ZStack {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(Color.primary.opacity(0.12))
                        .frame(width: 24, height: 24)
                    Image(systemName: systemImage)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.primary)
                }

                Text(title)
                    .font(.system(size: 13))

                Spacer()

                Text(selection[keyPath: label])
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(isHovered ? Color.primary.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
            .padding(.horizontal, 6)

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
        .onHover { isHovered = $0 }
    }
}

private struct MenuPopoverHoverRow<Content: View>: View {
    let action: () -> Void
    @ViewBuilder let content: Content
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            content
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(isHovered ? Color.primary.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

private enum MenuBarBadgeIcon {
    static func make(isVietnamese: Bool) -> NSImage {
        let size = NSSize(width: 22, height: 16)
        let image = NSImage(size: size, flipped: false) { rect in
            let config = NSImage.SymbolConfiguration(pointSize: 14.5, weight: .medium)
            if let symbol = NSImage(systemSymbolName: "interface.window.and.pointer.arrow", accessibilityDescription: nil)?
                .withSymbolConfiguration(config) {
                let aspect = symbol.size.width / max(symbol.size.height, 1)
                let drawH: CGFloat = 15
                let drawW = drawH * aspect
                let drawRect = NSRect(
                    x: (rect.width - drawW) / 2,
                    y: (rect.height - drawH) / 2,
                    width: drawW,
                    height: drawH
                )
                symbol.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1.0)
            }

            // Draw key dots inside the lower-left area of the window (clear of the pointer arrow)
            let dotAlpha: CGFloat = isVietnamese ? 0.95 : 0.45
            NSColor.black.withAlphaComponent(dotAlpha).setFill()

            let row1Y: CGFloat = 7.2
            let row2Y: CGFloat = 4.9
            let dotSize: CGFloat = 1.45

            for col in 0..<3 {
                let x = 4.2 + CGFloat(col) * 2.5
                NSBezierPath(roundedRect: NSRect(x: x, y: row1Y, width: dotSize, height: dotSize), xRadius: 0.4, yRadius: 0.4).fill()
            }

            // Bottom row: 1 dot + mini spacebar pill
            NSBezierPath(roundedRect: NSRect(x: 4.2, y: row2Y, width: dotSize, height: dotSize), xRadius: 0.4, yRadius: 0.4).fill()
            NSBezierPath(roundedRect: NSRect(x: 6.7, y: row2Y, width: 3.9, height: dotSize), xRadius: 0.4, yRadius: 0.4).fill()

            return true
        }
        image.isTemplate = true
        return image
    }
}
