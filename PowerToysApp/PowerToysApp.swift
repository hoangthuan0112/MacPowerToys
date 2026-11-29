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

    @State private var isRowHovered = false
    @State private var isMenuHovered = false
    @State private var isPresented = false
    @State private var closeTask: Task<Void, Never>?

    var body: some View {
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
        .background((isRowHovered || isPresented) ? Color.primary.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
        .padding(.horizontal, 6)
        .contentShape(Rectangle())
        .onTapGesture {
            isPresented.toggle()
        }
        .onHover { hovering in
            isRowHovered = hovering
            updatePresentation()
        }
        .background(
            ArrowlessSubmenuAnchor(isPresented: $isPresented) {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(options, id: \.self) { option in
                        MenuPopoverHoverRow {
                            selection = option
                            isPresented = false
                        } content: {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .semibold))
                                    .opacity(option == selection ? 1 : 0)
                                Text(option[keyPath: label])
                                    .font(.system(size: 13))
                                Spacer(minLength: 8)
                            }
                        }
                    }
                }
                .padding(6)
                .frame(minWidth: 205)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(.white.opacity(0.14), lineWidth: 0.75)
                )
                .onHover { hovering in
                    isMenuHovered = hovering
                    updatePresentation()
                }
            }
        )
    }

    private func updatePresentation() {
        closeTask?.cancel()
        if isRowHovered || isMenuHovered {
            isPresented = true
        } else {
            closeTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(180))
                guard !Task.isCancelled else { return }
                if !isRowHovered && !isMenuHovered {
                    isPresented = false
                }
            }
        }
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

private struct ArrowlessSubmenuAnchor<PanelContent: View>: NSViewRepresentable {
    @Binding var isPresented: Bool
    @ViewBuilder let content: () -> PanelContent

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        NSView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        let shouldPresent = isPresented
        let builtContent = AnyView(content())
        DispatchQueue.main.async {
            if shouldPresent {
                context.coordinator.show(anchorView: nsView, content: builtContent)
            } else {
                context.coordinator.close()
            }
        }
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        DispatchQueue.main.async {
            coordinator.close()
        }
    }

    @MainActor
    final class Coordinator {
        private var panel: NSPanel?
        private var hostingView: NSHostingView<AnyView>?

        func show(anchorView: NSView, content: AnyView) {
            guard let parentWindow = anchorView.window else { return }

            let hosting: NSHostingView<AnyView>
            if let existingHosting = hostingView {
                existingHosting.rootView = content
                hosting = existingHosting
            } else {
                let newHosting = NSHostingView(rootView: content)
                hostingView = newHosting
                hosting = newHosting
            }

            let fitting = hosting.fittingSize

            let activePanel: NSPanel
            if let existing = panel {
                activePanel = existing
            } else {
                let newPanel = NSPanel(
                    contentRect: NSRect(origin: .zero, size: fitting),
                    styleMask: [.borderless, .nonactivatingPanel],
                    backing: .buffered,
                    defer: false
                )
                newPanel.isOpaque = false
                newPanel.backgroundColor = .clear
                newPanel.hasShadow = true
                newPanel.level = .popUpMenu
                newPanel.contentView = hosting
                panel = newPanel
                activePanel = newPanel
            }

            let rectInWindow = anchorView.convert(anchorView.bounds, to: nil)
            let rectOnScreen = parentWindow.convertToScreen(rectInWindow)
            let screenFrame = parentWindow.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero

            var x = rectOnScreen.maxX + 4
            if x + fitting.width > screenFrame.maxX {
                x = rectOnScreen.minX - fitting.width - 4
            }
            var y = rectOnScreen.maxY - fitting.height
            if y < screenFrame.minY {
                y = screenFrame.minY + 4
            }

            let targetFrame = NSRect(x: x, y: y, width: fitting.width, height: fitting.height)
            if activePanel.frame != targetFrame {
                activePanel.setFrame(targetFrame, display: true)
            }
            if !activePanel.isVisible {
                activePanel.orderFrontRegardless()
            }
        }

        func close() {
            panel?.orderOut(nil)
            panel = nil
            hostingView = nil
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
