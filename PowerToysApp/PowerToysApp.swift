import SwiftUI
import PowerToysCore

@main
struct PowerToysApp: App {
    @StateObject private var appState = AppState()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        MenuBarExtra {
            MenuBarPopoverView(appState: appState) {
                NSApp.setActivationPolicy(.regular)
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "settings")
            }
            .environment(\.locale, appState.effectiveLocale)
        } label: {
            Image(systemName: "command")
                .accessibilityLabel(appState.isVietnameseEnabled ? L("menubar.accessibility.vi") : L("menubar.accessibility.en"))
        }
        .menuBarExtraStyle(.window)

        Window(L("settings.window.title"), id: "settings") {
            SettingsView(appState: appState)
                .environment(\.locale, appState.effectiveLocale)
                .onAppear {
                    NSApp.setActivationPolicy(.regular)
                }
                .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { notification in
                    if let window = notification.object as? NSWindow,
                       (window.identifier?.rawValue.contains("settings") == true || window.title == L("settings.window.title")) {
                        DispatchQueue.main.async {
                            NSApp.setActivationPolicy(.accessory)
                        }
                    }
                }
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
                        Text(L("menubar.accessibilityBanner"))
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
                Text(L("menubar.vietnameseIME"))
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
                Text(L("menubar.imeOptions"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 14)
                    .padding(.top, 8)
                    .padding(.bottom, 2)

                MenuPopoverPickerRow(
                    title: L("menubar.inputMethod"),
                    systemImage: "keyboard",
                    tint: .blue,
                    selection: $appState.inputMethod,
                    options: InputMethod.allCases,
                    label: \.displayName
                )

                MenuPopoverPickerRow(
                    title: L("menubar.encoding"),
                    systemImage: "textformat.abc",
                    tint: .indigo,
                    selection: $appState.characterEncoding,
                    options: CharacterEncoding.allCases,
                    label: \.displayName
                )

                MenuPopoverToggleRow(
                    title: L("menubar.macros"),
                    systemImage: "text.badge.plus",
                    tint: .purple,
                    isOn: $appState.macrosEnabled
                )

                MenuPopoverToggleRow(
                    title: L("menubar.gameMode"),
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
                MenuPopoverDeviceHeader(title: L("menubar.externalMouse"), deviceNames: appState.connectedExternalMice.map(\.name))

                if appState.connectedExternalMice.isEmpty {
                    MenuPopoverPlaceholderRow(systemImage: "computermouse.fill", text: L("menubar.noExternalMouse"))
                } else {
                    MenuPopoverToggleRow(
                        title: L("menubar.smoothScroll"),
                        systemImage: "computermouse.fill",
                        tint: .orange,
                        isOn: $appState.smoothScrollingEnabled
                    )

                    MenuPopoverToggleRow(
                        title: L("menubar.reverseMouseScroll"),
                        systemImage: "arrow.up.arrow.down",
                        tint: .orange,
                        isOn: $appState.reverseMouseScroll
                    )

                    MenuPopoverToggleRow(
                        title: L("menubar.mouseBackForward"),
                        systemImage: "arrow.left.arrow.right",
                        tint: .orange,
                        isOn: $appState.mouseButtonBackForward
                    )
                }
            }
            .padding(.bottom, 4)

            Divider()
                .padding(.horizontal, 12)

            // Section 3: Bàn phím ngoài
            VStack(alignment: .leading, spacing: 2) {
                MenuPopoverDeviceHeader(
                    title: L("menubar.externalKeyboard"),
                    deviceNames: appState.connectedExternalKeyboards.map { appState.displayName(for: $0) }
                )

                if appState.connectedExternalKeyboards.isEmpty {
                    MenuPopoverPlaceholderRow(systemImage: "keyboard", text: L("menubar.noExternalKeyboard"))
                } else {
                    MenuPopoverToggleRow(
                        title: L("menubar.keyboardRemap"),
                        systemImage: "command",
                        tint: .teal,
                        isOn: $appState.keyboardRemapEnabled
                    )

                    if appState.keyboardRemapEnabled {
                        ForEach(appState.connectedExternalKeyboards) { keyboard in
                            let ruleCount = appState.profile(for: keyboard)?.effectiveRules.count ?? 0
                            let keyboardName = appState.displayName(for: keyboard)
                            MenuPopoverToggleRow(
                                title: ruleCount > 0
                                    ? L("menubar.keyboardRulesCount", keyboardName, ruleCount)
                                    : L("menubar.keyboardNoRules", keyboardName),
                                systemImage: "keyboard.fill",
                                tint: .teal,
                                isOn: Binding(
                                    get: { ruleCount > 0 && (appState.profile(for: keyboard)?.isEnabled ?? false) },
                                    set: { value in appState.updateProfile(for: keyboard) { $0.isEnabled = value } }
                                )
                            )
                            .disabled(ruleCount == 0)
                        }
                    }
                }
            }
            .padding(.bottom, 4)

            Divider()
                .padding(.horizontal, 12)

            // Section 4: Giữ máy thức
            VStack(alignment: .leading, spacing: 2) {
                MenuPopoverDeviceHeader(
                    title: L("menubar.system"),
                    deviceNames: appState.keepAwakeEnabled ? [keepAwakeStatus] : []
                )

                MenuPopoverToggleRow(
                    title: L("menubar.keepAwake"),
                    systemImage: "cup.and.heat.waves.fill",
                    tint: .brown,
                    isOn: $appState.keepAwakeEnabled
                )

                if appState.keepAwakeEnabled {
                    MenuPopoverPickerRow(
                        title: L("menubar.keepAwakeDuration"),
                        systemImage: "timer",
                        tint: .brown,
                        selection: $appState.keepAwakeDuration,
                        options: KeepAwakeDuration.allCases,
                        label: \.displayName
                    )

                    MenuPopoverToggleRow(
                        title: L("menubar.keepDisplayOn"),
                        systemImage: "display",
                        tint: .brown,
                        isOn: $appState.keepAwakeDisplayOn
                    )
                }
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
                        Text(L("menubar.openSettings"))
                            .font(.system(size: 13))
                        Spacer()
                        Text("⌘,")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
                .keyboardShortcut(",", modifiers: .command)

                Divider()
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)

                MenuPopoverHoverRow {
                    NSApplication.shared.terminate(nil)
                } content: {
                    HStack {
                        Text(L("menubar.quit"))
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

    private var keepAwakeStatus: String {
        guard let until = appState.keepAwakeUntil else { return L("menubar.keepAwake.indefinitely") }
        return L("menubar.keepAwake.until", until.formatted(date: .omitted, time: .shortened))
    }
}

private struct MenuPopoverDeviceHeader: View {
    let title: String
    let deviceNames: [String]

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer()
            if let first = deviceNames.first {
                Text(deviceNames.count > 1 ? "\(first) +\(deviceNames.count - 1)" : first)
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 2)
    }
}

private struct MenuPopoverPlaceholderRow: View {
    let systemImage: String
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(Color.primary.opacity(0.10))
                    .frame(width: 24, height: 24)
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
            }

            Text(text)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)

            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 5)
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
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(isExpanded ? Color.accentColor : Color.primary.opacity(0.12))
                            .frame(width: 24, height: 24)
                        Image(systemName: systemImage)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(isExpanded ? .white : .primary)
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
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .background(isHovered ? Color.primary.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 6)
            .onHover { isHovered = $0 }

            if isExpanded {
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(options, id: \.self) { option in
                        MenuPopoverOptionRow(
                            title: option[keyPath: label],
                            isSelected: option == selection
                        ) {
                            selection = option
                            withAnimation(.easeInOut(duration: 0.14)) {
                                isExpanded = false
                            }
                        }
                    }
                }
                .padding(.leading, 34)
                .padding(.trailing, 8)
                .padding(.vertical, 2)
            }
        }
    }
}

private struct MenuPopoverOptionRow: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .opacity(isSelected ? 1 : 0)
                    .frame(width: 14)

                Text(title)
                    .font(.system(size: 12.5, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(isSelected ? .primary : .secondary)

                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(isHovered ? Color.primary.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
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
