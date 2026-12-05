import SwiftUI
import AppKit
import UniformTypeIdentifiers
import ServiceManagement
import PowerToysCore

enum SettingsSection: String, CaseIterable, Identifiable {
    case general
    case keyboard
    case mouse
    case externalKeyboard
    case macros
    case excludedApps
    case gameMode
    case keepAwake

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return L("settings.section.general")
        case .keyboard: return L("settings.section.keyboard")
        case .mouse: return L("settings.section.mouse")
        case .externalKeyboard: return L("settings.section.externalKeyboard")
        case .macros: return L("settings.section.macros")
        case .excludedApps: return L("settings.section.excludedApps")
        case .gameMode: return L("settings.section.gameMode")
        case .keepAwake: return L("settings.section.keepAwake")
        }
    }

    var systemImage: String {
        switch self {
        case .general: return "gearshape.fill"
        case .keyboard: return "keyboard"
        case .mouse: return "computermouse.fill"
        case .externalKeyboard: return "command.square.fill"
        case .macros: return "text.badge.plus"
        case .excludedApps: return "app.badge.checkmark"
        case .gameMode: return "gamecontroller.fill"
        case .keepAwake: return "cup.and.heat.waves.fill"
        }
    }

    var badgeColor: Color {
        switch self {
        case .general: return .gray
        case .keyboard: return .blue
        case .mouse: return .orange
        case .externalKeyboard: return .teal
        case .macros: return .purple
        case .excludedApps: return .green
        case .gameMode: return .pink
        case .keepAwake: return .brown
        }
    }
}

struct SettingsView: View {
    @ObservedObject var appState: AppState
    @State private var selectedSection: SettingsSection = .general

    var body: some View {
        NavigationSplitView {
            List(SettingsSection.allCases, selection: $selectedSection) { section in
                HStack(spacing: 8) {
                    Image(systemName: section.systemImage)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 20, height: 20)
                        .background(section.badgeColor.gradient, in: RoundedRectangle(cornerRadius: 5))
                    Text(section.title)
                        .font(.system(size: 13))
                }
                .tag(section)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 240)
        } detail: {
            Group {
                switch selectedSection {
                case .general:
                    GeneralSettingsTab(appState: appState)
                case .keyboard:
                    KeyboardSettingsTab(appState: appState)
                case .mouse:
                    MouseSettingsTab(appState: appState)
                case .externalKeyboard:
                    ExternalKeyboardTab(appState: appState)
                case .macros:
                    MacrosSettingsTab(appState: appState)
                case .excludedApps:
                    ExcludedAppsTab(appState: appState)
                case .gameMode:
                    GameModeTab(appState: appState)
                case .keepAwake:
                    KeepAwakeTab(appState: appState)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .navigationTitle(selectedSection.title)
        }
        .frame(minWidth: 660, idealWidth: 700, minHeight: 440, idealHeight: 480)
    }
}

private struct KeyboardSettingsTab: View {
    @ObservedObject var appState: AppState

    var body: some View {
        Form {
            Toggle(L("settings.keyboard.enable"), isOn: $appState.isVietnameseEnabled)

            Picker(L("settings.keyboard.inputMethod"), selection: $appState.inputMethod) {
                ForEach(InputMethod.allCases, id: \.self) { method in
                    Text(method.displayName).tag(method)
                }
            }

            Picker(L("settings.keyboard.encoding"), selection: $appState.characterEncoding) {
                ForEach(CharacterEncoding.allCases, id: \.self) { encoding in
                    Text(encoding.displayName).tag(encoding)
                }
            }

            Picker(L("settings.keyboard.toneStyle"), selection: $appState.toneStyle) {
                ForEach(TonePlacementStyle.allCases, id: \.self) { style in
                    Text(style.displayName).tag(style)
                }
            }

            if appState.inputMethod == .custom {
                Section(L("settings.keyboard.customKeys")) {
                    HStack {
                        CustomKeyField(title: L("settings.keyboard.key.acute"), text: $appState.customKeyMapping.acute)
                        CustomKeyField(title: L("settings.keyboard.key.grave"), text: $appState.customKeyMapping.grave)
                        CustomKeyField(title: L("settings.keyboard.key.hook"), text: $appState.customKeyMapping.hook)
                        CustomKeyField(title: L("settings.keyboard.key.tilde"), text: $appState.customKeyMapping.tilde)
                        CustomKeyField(title: L("settings.keyboard.key.dot"), text: $appState.customKeyMapping.dot)
                        CustomKeyField(title: L("settings.keyboard.key.removeTone"), text: $appState.customKeyMapping.removeTone)
                    }
                    HStack {
                        CustomKeyField(title: L("settings.keyboard.key.circumflex"), text: $appState.customKeyMapping.circumflex)
                        CustomKeyField(title: L("settings.keyboard.key.horn"), text: $appState.customKeyMapping.horn)
                        CustomKeyField(title: L("settings.keyboard.key.breve"), text: $appState.customKeyMapping.breve)
                        CustomKeyField(title: L("settings.keyboard.key.dStroke"), text: $appState.customKeyMapping.dStroke)
                    }
                }
            }

            Toggle(L("settings.keyboard.macros"), isOn: $appState.macrosEnabled)
        }
        .formStyle(.grouped)
    }
}

private struct GeneralSettingsTab: View {
    @ObservedObject var appState: AppState
    @State private var loginItemStatus = SMAppService.mainApp.status
    @State private var loginItemError: String?

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    var body: some View {
        Form {
            Section(L("settings.general.language.section")) {
                Picker(L("settings.general.language.picker"), selection: $appState.appLanguage) {
                    ForEach(AppLanguage.allCases, id: \.self) { language in
                        Text(language.displayName).tag(language)
                    }
                }
            }

            Section(L("settings.general.startup.section")) {
                Toggle(L("settings.general.startup.launchAtLogin"), isOn: Binding(
                    get: { loginItemStatus == .enabled || loginItemStatus == .requiresApproval },
                    set: setLaunchAtLogin
                ))
                if loginItemStatus == .requiresApproval {
                    HStack {
                        WarningRow(text: L("settings.general.startup.requiresApproval"))
                        Spacer()
                        Button(L("settings.general.startup.openSettings")) { SMAppService.openSystemSettingsLoginItems() }
                    }
                }
                if let loginItemError {
                    WarningRow(text: loginItemError)
                }
            }

            Section(L("settings.general.permissions.section")) {
                HStack {
                    Image(systemName: appState.hasAccessibilityPermission ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(appState.hasAccessibilityPermission ? .green : .orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("settings.general.permissions.accessibility"))
                        Text(appState.hasAccessibilityPermission ? L("settings.general.permissions.granted") : L("settings.general.permissions.required"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(appState.hasAccessibilityPermission ? L("settings.general.permissions.recheck") : L("settings.general.permissions.grant")) {
                        appState.refreshAccessibilityAndHook(prompt: !appState.hasAccessibilityPermission)
                    }
                }
            }

            Section {
                Toggle(L("settings.general.community.autoSync"), isOn: $appState.autoSyncCommunityEnabled)
                Text(L("settings.general.community.description"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text(L("settings.general.community.section"))
            } footer: {
                HStack(spacing: 8) {
                    if appState.isSyncingAll {
                        ProgressView().controlSize(.small)
                    }
                    if !appState.communitySyncStatus.isEmpty {
                        Text(appState.communitySyncStatus)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Button(L("settings.general.community.syncNow")) {
                        Task { await appState.syncAll(includeMacroPresets: false) }
                    }
                    .disabled(appState.isSyncingAll)
                }
                .padding(.top, 4)
            }

            Section(L("settings.general.about.section")) {
                LabeledContent(L("settings.general.about.version"), value: appVersion)
                LabeledContent(L("settings.general.about.author")) {
                    Link("Hoang Thuan", destination: URL(string: "https://www.hoangthuan.space/")!)
                }
                LabeledContent(L("settings.general.about.sourceCode")) {
                    Link("GitHub", destination: URL(string: "https://github.com/hoangthuan0112/MacPowerToys")!)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { loginItemStatus = SMAppService.mainApp.status }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        loginItemError = nil
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            loginItemError = L("settings.general.startup.error", error.localizedDescription)
        }
        loginItemStatus = SMAppService.mainApp.status
    }
}


private struct CustomKeyField: View {
    let title: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            TextField("", text: Binding(
                get: { text },
                set: { text = String($0.prefix(1)) }
            ))
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(.center)
            .frame(width: 40)
        }
    }
}

private struct MouseSettingsTab: View {
    @ObservedObject var appState: AppState

    var body: some View {
        Form {
            Section(L("settings.mouse.connected.section")) {
                if appState.connectedExternalMice.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "computermouse")
                            .foregroundStyle(.secondary)
                        Text(L("settings.mouse.connected.empty"))
                            .foregroundStyle(.secondary)
                    }
                } else {
                    ForEach(appState.connectedExternalMice) { mouse in
                        HStack {
                            DeviceIconTile(systemImage: "computermouse.fill", tint: SettingsSection.mouse.badgeColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(mouse.name)
                                    .font(.body)
                                if let manufacturer = mouse.manufacturer {
                                    Text(manufacturer)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Text(mouse.displayTransport)
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(.quaternary, in: Capsule())
                        }
                    }
                }
            }

            Section(L("settings.mouse.scroll.section")) {
                Toggle(L("settings.mouse.scroll.smooth"), isOn: $appState.smoothScrollingEnabled)
                Toggle(L("settings.mouse.scroll.reverse"), isOn: $appState.reverseMouseScroll)

                HStack {
                    Text(L("settings.mouse.scroll.speed", String(format: "%.2fx", appState.mouseScrollSpeed)))
                    Slider(value: $appState.mouseScrollSpeed, in: 0.25...3.0, step: 0.25)
                }
            }

            Section(L("settings.mouse.buttons.section")) {
                Toggle(L("settings.mouse.buttons.backForward"), isOn: $appState.mouseButtonBackForward)
            }
        }
        .formStyle(.grouped)
    }
}

private struct ExternalKeyboardTab: View {
    @ObservedObject var appState: AppState
    @State private var isManagingCatalog = false

    private var needsAccessibilityForShortcuts: Bool {
        !appState.hasAccessibilityPermission
            && appState.keyboardProfiles.contains { $0.isEnabled && $0.rules.contains { $0.shortcut != nil } }
    }

    var body: some View {
        Form {
            Section {
                Toggle(L("settings.extKeyboard.enable"), isOn: $appState.keyboardRemapEnabled)
                Text(L("settings.extKeyboard.description"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if appState.isKarabinerRunning || appState.hasGlobalUserKeyMapping || appState.keyboardRemapStatus != nil
                || needsAccessibilityForShortcuts || appState.droppedShortcutRules > 0 {
                Section(L("settings.extKeyboard.warnings.section")) {
                    if needsAccessibilityForShortcuts {
                        WarningRow(text: L("settings.extKeyboard.warnings.shortcutAccessibility"))
                    }
                    if appState.droppedShortcutRules > 0 {
                        WarningRow(text: L("settings.extKeyboard.warnings.tooManyShortcuts", appState.droppedShortcutRules))
                    }
                    if appState.isKarabinerRunning {
                        WarningRow(text: L("settings.extKeyboard.warnings.karabiner"))
                    }
                    if appState.hasGlobalUserKeyMapping {
                        WarningRow(text: L("settings.extKeyboard.warnings.globalMapping"))
                    }
                    if let status = appState.keyboardRemapStatus {
                        WarningRow(text: status)
                    }
                }
            }

            Section {
                if appState.connectedExternalKeyboards.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "keyboard")
                            .foregroundStyle(.secondary)
                        Text(L("settings.extKeyboard.connected.empty"))
                            .foregroundStyle(.secondary)
                    }
                } else {
                    ForEach(appState.connectedExternalKeyboards) { keyboard in
                        KeyboardProfileEditor(appState: appState, keyboard: keyboard)
                    }
                }
            } header: {
                Text(L("settings.extKeyboard.connected.section"))
            } footer: {
                HStack {
                    Spacer()
                    Button(L("settings.extKeyboard.reapply")) {
                        appState.reapplyKeyboardRemap()
                        appState.refreshKeyboardRemapConflicts()
                    }
                }
                .padding(.top, 4)
            }

            Section {
                LabeledContent(L("settings.extKeyboard.catalog.builtIn"), value: KnownKeyboardCatalog.defaultNamesByKey.count.formatted())
                LabeledContent(L("settings.extKeyboard.catalog.fromGithub"), value: appState.knownKeyboardNames.count.formatted())
                Text(L("settings.extKeyboard.catalog.description"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text(L("settings.extKeyboard.catalog.section"))
            } footer: {
                HStack(spacing: 8) {
                    if appState.syncingLists.contains(.keyboards) {
                        ProgressView().controlSize(.small)
                    }
                    if let status = appState.syncStatus[.keyboards] {
                        Text(status)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Spacer()
                    Button(L("settings.sync.manage")) { isManagingCatalog = true }
                    Button(L("settings.apps.syncGithub")) {
                        Task { await appState.sync(.keyboards) }
                    }
                    .disabled(appState.syncingLists.contains(.keyboards))
                }
                .padding(.top, 4)
            }
        }
        .formStyle(.grouped)
        .sheet(isPresented: $isManagingCatalog) {
            SyncedItemsSheet(appState: appState, list: .keyboards, title: L("settings.extKeyboard.catalog.section"))
        }
        .onAppear { appState.refreshKeyboardRemapConflicts() }
    }
}

private struct WarningRow: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(text)
                .font(.callout)
        }
    }
}

/// Leading icon for a device row: white glyph on a tinted rounded tile, matching the sidebar
/// badges and System Settings' list icons.
private struct DeviceIconTile: View {
    let systemImage: String
    let tint: Color

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(tint.gradient, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .accessibilityHidden(true)
    }
}

private struct RuleSheetRequest: Identifiable {
    let id = UUID()
    /// nil = add a new rule.
    let rule: KeyRemapRule?
}

private struct KeyboardProfileEditor: View {
    @ObservedObject var appState: AppState
    let keyboard: ConnectedKeyboardDevice
    @State private var ruleSheet: RuleSheetRequest?
    @State private var isConfirmingReset = false
    @State private var isRenaming = false
    @State private var renameDraft = ""

    private var profile: KeyboardProfile? { appState.profile(for: keyboard) }
    private var displayName: String { appState.displayName(for: keyboard) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                DeviceIconTile(systemImage: "keyboard.fill", tint: SettingsSection.externalKeyboard.badgeColor)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(displayName)
                        Button {
                            renameDraft = profile?.customName ?? displayName
                            isRenaming = true
                        } label: {
                            Image(systemName: "pencil")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .help(L("settings.extKeyboard.rename"))
                    }
                    Text([
                        displayName != keyboard.name ? keyboard.name : nil,
                        keyboard.manufacturer,
                        String(format: "%04X:%04X", keyboard.vendorID, keyboard.productID)
                    ]
                        .compactMap { $0 }
                        .joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(keyboard.displayTransport)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.quaternary, in: Capsule())
                Toggle("", isOn: Binding(
                    get: { profile?.isEnabled ?? false },
                    set: { value in appState.updateProfile(for: keyboard) { $0.isEnabled = value } }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }

            if let rules = profile?.rules, !rules.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(rules.enumerated()), id: \.element.id) { index, rule in
                        if index > 0 {
                            Divider()
                        }
                        HStack {
                            Text(rule.from.displayName)
                            Image(systemName: "arrow.right")
                                .foregroundStyle(.secondary)
                            if let shortcut = rule.shortcut {
                                ShortcutKeycaps(shortcut: shortcut)
                            } else {
                                Text(rule.targetDisplayName)
                            }
                            Spacer()
                            Button {
                                ruleSheet = RuleSheetRequest(rule: rule)
                            } label: {
                                Image(systemName: "pencil")
                            }
                            .buttonStyle(.borderless)
                            .help(L("settings.extKeyboard.editRule"))
                            Button {
                                appState.updateProfile(for: keyboard) { profile in
                                    profile.rules.removeAll { $0.id == rule.id }
                                }
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                            .help(L("settings.extKeyboard.deleteRule"))
                        }
                        .font(.callout)
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { ruleSheet = RuleSheetRequest(rule: rule) }
                    }
                }
            } else {
                Text(L("settings.extKeyboard.noRules"))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Spacer()
                Menu {
                    Section(L("settings.extKeyboard.addPreset")) {
                        ForEach(KeyboardRemapPreset.all) { preset in
                            Button(preset.name) { apply(preset) }
                        }
                    }
                    Divider()
                    Button(L("settings.extKeyboard.rename")) {
                        renameDraft = profile?.customName ?? displayName
                        isRenaming = true
                    }
                    Button(L("settings.common.restoreDefaults"), role: .destructive) {
                        isConfirmingReset = true
                    }
                    .disabled(profile == nil)
                } label: {
                    EllipsisLabel()
                }
                .moreMenuStyle()
                .help(L("settings.extKeyboard.moreOptions"))

                Button(L("settings.extKeyboard.addRule")) { ruleSheet = RuleSheetRequest(rule: nil) }
            }
        }
        .padding(.vertical, 4)
        .sheet(item: $ruleSheet) { request in
            AddRemapRuleSheet(
                existingRules: profile?.rules ?? [],
                editing: request.rule,
                onBeginCapture: { appState.beginKeyCapture(for: keyboard) },
                onEndCapture: { appState.endKeyCapture() },
                onBeginShortcutCapture: { appState.beginShortcutCapture($0) },
                onEndShortcutCapture: { appState.endShortcutCapture() }
            ) { rule in
                appState.updateProfile(for: keyboard) { profile in
                    if let index = profile.rules.firstIndex(where: { $0.id == rule.id }) {
                        // Edit in place, keeping the row's position.
                        profile.rules[index] = rule
                        profile.rules.removeAll { $0.from == rule.from && $0.id != rule.id }
                    } else {
                        profile.rules.removeAll { $0.from == rule.from }
                        profile.rules.append(rule)
                    }
                }
            }
        }
        .alert(L("settings.extKeyboard.renameDialog.title"), isPresented: $isRenaming) {
            TextField(L("settings.extKeyboard.renameDialog.placeholder"), text: $renameDraft)
            Button(L("settings.common.save")) {
                appState.renameKeyboard(keyboard, customName: renameDraft)
            }
            if profile?.customName != nil {
                Button(L("settings.extKeyboard.renameDialog.reset"), role: .destructive) {
                    appState.renameKeyboard(keyboard, customName: nil)
                }
            }
            Button(L("settings.common.cancel"), role: .cancel) {}
        } message: {
            Text(L("settings.extKeyboard.renameDialog.message", keyboard.name))
        }
        .confirmationDialog(
            L("settings.extKeyboard.resetDialog.title", displayName),
            isPresented: $isConfirmingReset
        ) {
            Button(L("settings.common.restore"), role: .destructive) { appState.resetKeyboard(keyboard) }
        } message: {
            Text(L("settings.extKeyboard.resetDialog.message"))
        }
    }

    private func apply(_ preset: KeyboardRemapPreset) {
        appState.updateProfile(for: keyboard) { profile in
            let incoming = preset.makeRules()
            let sources = Set(incoming.map(\.from))
            profile.rules.removeAll { sources.contains($0.from) }
            profile.rules.append(contentsOf: incoming)
        }
    }
}

private struct KeyPicker: View {
    let title: String
    @Binding var selection: HIDKey

    var body: some View {
        Picker(title, selection: $selection) {
            ForEach(HIDKey.catalog, id: \.key) { item in
                Text(item.name).tag(item.key)
            }
            if !HIDKey.catalog.contains(where: { $0.key == selection }) {
                Text(selection.displayName).tag(selection)
            }
        }
    }
}

/// Listens for the next key press in the app's windows and swallows it.
/// Modifier keys (incl. Caps Lock and Fn) arrive as `flagsChanged`.
@MainActor
private final class KeyPressRecorder: ObservableObject {
    enum Mode { case singleKey, shortcut }

    @Published private(set) var isRecording = false
    private var monitor: Any?
    private var onFinish: (() -> Void)?

    func start(mode: Mode, onStart: () -> Void = {}, onFinish: @escaping () -> Void = {},
               onKey: @escaping (UInt16, NSEvent.ModifierFlags) -> Void) {
        stop()
        onStart()
        isRecording = true
        self.onFinish = onFinish
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            guard let self, self.isRecording else { return event }
            let code = event.keyCode
            switch (mode, event.type) {
            case (_, .keyDown) where !event.isARepeat:
                onKey(code, event.modifierFlags)
                self.stop()
            case (.singleKey, .flagsChanged) where Self.isPress(event):
                onKey(code, [])
                self.stop()
            default:
                break
            }
            return nil
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if isRecording {
            isRecording = false
            onFinish?()
        }
        onFinish = nil
    }

    /// A `flagsChanged` for a modifier going down (Caps Lock toggles, so any change counts).
    private static func isPress(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags
        switch event.keyCode {
        case 0x39: return true
        case 0x38, 0x3C: return flags.contains(.shift)
        case 0x3B, 0x3E: return flags.contains(.control)
        case 0x3A, 0x3D: return flags.contains(.option)
        case 0x37, 0x36: return flags.contains(.command)
        case 0x3F: return flags.contains(.function)
        default: return false
        }
    }
}

/// A shortcut drawn as separate keycaps: [⌘] [Space].
private struct ShortcutKeycaps: View {
    let shortcut: KeyShortcut

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(shortcut.displayParts.enumerated()), id: \.offset) { _, part in
                Text(part)
                    .font(.callout.weight(.medium))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .frame(minWidth: 22)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 5))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(shortcut.displayName)
    }
}

private struct RecordKeyButton: View {
    let isRecording: Bool
    let idleTitle: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(isRecording ? L("settings.addRemap.recording") : idleTitle,
                  systemImage: isRecording ? "record.circle" : "keyboard")
        }
        .tint(isRecording ? .red : nil)
        .foregroundStyle(isRecording ? .red : .primary)
    }
}

private struct MacrosSettingsTab: View {
    @ObservedObject var appState: AppState
    @State private var isAdding = false
    @State private var isManagingSynced = false

    var body: some View {
        Form {
            Section {
                if appState.macros.isEmpty {
                    Text(L("settings.macros.empty"))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(appState.macros) { macro in
                        HStack {
                            Text(macro.trigger)
                                .fontWeight(.semibold)
                                .frame(width: 90, alignment: .leading)
                            Image(systemName: "arrow.right")
                                .foregroundStyle(.secondary)
                            Text(macro.replacement)
                            Spacer()
                            if appState.isSynced(macro.trigger, in: .macros) {
                                SyncBadge()
                            }
                            Button(role: .destructive) {
                                appState.removeMacro(macro)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                            .help(L("settings.common.delete"))
                        }
                    }
                }
            } header: {
                Text(L("settings.macros.listHeader"))
            } footer: {
                ListActionBar(
                    addTitle: L("settings.macros.add"),
                    isBusy: appState.syncingLists.contains(.macros),
                    status: appState.syncStatus[.macros] ?? "",
                    onAdd: { isAdding = true }
                ) {
                    Button(L("settings.macros.loadPresets")) {
                        Task { await appState.sync(.macros) }
                    }
                    .disabled(appState.syncingLists.contains(.macros))
                    Button(L("settings.sync.manage")) { isManagingSynced = true }
                    Divider()
                    Button(L("settings.common.importJSON")) { appState.importMacrosFromFile() }
                    Button(L("settings.common.exportJSON")) { appState.exportMacrosToFile() }
                        .disabled(appState.macros.isEmpty)
                }
            }
        }
        .formStyle(.grouped)
        .sheet(isPresented: $isAdding) {
            AddMacroSheet(existingTriggers: Set(appState.macros.map(\.trigger))) { trigger, replacement in
                appState.addMacro(trigger: trigger, replacement: replacement)
            }
        }
        .sheet(isPresented: $isManagingSynced) {
            SyncedItemsSheet(appState: appState, list: .macros, title: L("settings.sync.sheet.title.macros"))
        }
    }
}

private struct ExcludedAppsTab: View {
    @ObservedObject var appState: AppState

    var body: some View {
        Form {
            Section {
                Toggle(L("settings.excludedApps.terminals"), isOn: $appState.excludeIntegratedTerminals)
            }

            AppListSection(
                appState: appState,
                kind: .excluded,
                title: L("settings.excludedApps.listTitle"),
                emptyText: L("settings.excludedApps.empty"),
                apps: appState.excludedApps,
                sheet: .init(
                    title: L("settings.excludedApps.sheet.title"),
                    message: L("settings.excludedApps.sheet.message"),
                    systemImage: "app.badge.checkmark",
                    tint: .green,
                    namePlaceholder: "Visual Studio Code",
                    bundlePlaceholder: "com.microsoft.VSCode"
                )
            )
        }
        .formStyle(.grouped)
    }
}

private struct GameModeTab: View {
    @ObservedObject var appState: AppState

    var body: some View {
        Form {
            Section {
                Toggle(L("settings.gameMode.enable"), isOn: $appState.gameModeEnabled)
                Text(L("settings.gameMode.description"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            AppListSection(
                appState: appState,
                kind: .game,
                title: L("settings.gameMode.listTitle"),
                emptyText: L("settings.gameMode.empty"),
                apps: appState.gameApps,
                sheet: .init(
                    title: L("settings.gameMode.sheet.title"),
                    message: L("settings.gameMode.sheet.message"),
                    systemImage: "gamecontroller.fill",
                    tint: .pink,
                    namePlaceholder: "League of Legends",
                    bundlePlaceholder: "com.riotgames.LeagueofLegends.GameClient"
                )
            )
        }
        .formStyle(.grouped)
    }
}

private struct KeepAwakeTab: View {
    @ObservedObject var appState: AppState

    var body: some View {
        Form {
            Section {
                Toggle(L("settings.keepAwake.enable"), isOn: $appState.keepAwakeEnabled)
                Text(L("settings.keepAwake.description"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } footer: {
                Text(L("settings.keepAwake.footer"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if appState.keepAwakeEnabled {
                Section {
                    Picker(L("settings.keepAwake.duration"), selection: $appState.keepAwakeDuration) {
                        ForEach(KeepAwakeDuration.allCases, id: \.self) { duration in
                            Text(duration.displayName).tag(duration)
                        }
                    }
                    LabeledContent(L("settings.keepAwake.status")) {
                        if let until = appState.keepAwakeUntil {
                            Text(L("menubar.keepAwake.until", until.formatted(date: .omitted, time: .shortened)))
                        } else {
                            Text(L("menubar.keepAwake.indefinitely"))
                        }
                    }
                    Toggle(L("settings.keepAwake.displayOn"), isOn: $appState.keepAwakeDisplayOn)
                }
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - App list section

private struct AppListSection: View {
    @ObservedObject var appState: AppState
    let kind: AppState.AppListKind
    let title: String
    let emptyText: String
    let apps: [ExcludedApp]
    let sheet: AddAppSheet.Style

    @State private var isAdding = false
    @State private var isConfirmingReset = false
    @State private var isManagingSynced = false

    var body: some View {
        Section {
            if apps.isEmpty {
                Text(emptyText)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(apps) { app in
                    HStack {
                        AppIconView(bundleID: app.id)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(app.name).fontWeight(.medium)
                            Text(app.id).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if appState.isSynced(app.id, in: kind.list) {
                            SyncBadge()
                        }
                        Button(role: .destructive) {
                            appState.removeApp(id: app.id, kind: kind)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                        .help(L("settings.common.delete"))
                    }
                }
            }
        } header: {
            Text(title)
        } footer: {
            ListActionBar(
                addTitle: L("settings.apps.add"),
                isBusy: appState.syncingLists.contains(kind.list),
                status: appState.syncStatus[kind.list] ?? "",
                onAdd: { isAdding = true }
            ) {
                Button(L("settings.apps.syncGithub")) {
                    Task { await appState.sync(kind.list) }
                }
                .disabled(appState.syncingLists.contains(kind.list))
                Button(L("settings.sync.manage")) { isManagingSynced = true }
                Divider()
                Button(L("settings.common.importJSON")) { appState.importAppsFromFile(kind: kind) }
                Button(L("settings.common.exportJSON")) { appState.exportAppsToFile(kind: kind) }
                    .disabled(apps.isEmpty)
                Divider()
                Button(L("settings.common.restoreDefaults"), role: .destructive) { isConfirmingReset = true }
            }
        }
        .sheet(isPresented: $isAdding) {
            AddAppSheet(style: sheet, existingIDs: Set(apps.map(\.id))) { id, name in
                appState.addApp(id: id, name: name, kind: kind)
            }
        }
        .sheet(isPresented: $isManagingSynced) {
            SyncedItemsSheet(appState: appState, list: kind.list, title: title)
        }
        .confirmationDialog(L("settings.apps.resetDialog.title"), isPresented: $isConfirmingReset) {
            Button(L("settings.common.restore"), role: .destructive) { appState.restoreDefaultApps(kind: kind) }
        } message: {
            Text(L("settings.apps.resetDialog.message"))
        }
    }
}

private struct AppIconView: View {
    let bundleID: String

    var body: some View {
        Group {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
            } else {
                Image(systemName: "app.dashed")
                    .resizable()
                    .foregroundStyle(.tertiary)
                    .padding(3)
            }
        }
        .frame(width: 24, height: 24)
    }
}

/// Trailing button row shown under a list card, like "Add Group…  Add User…" in System Settings.
private struct ListActionBar<MenuItems: View>: View {
    let addTitle: String
    let isBusy: Bool
    let status: String
    let onAdd: () -> Void
    @ViewBuilder let menuItems: () -> MenuItems

    var body: some View {
        HStack(spacing: 8) {
            if isBusy {
                ProgressView().controlSize(.small)
            }
            if !status.isEmpty {
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            Menu {
                menuItems()
            } label: {
                EllipsisLabel()
            }
            .moreMenuStyle()
            .help(L("settings.list.moreHelp"))

            Button(addTitle, action: onAdd)
        }
        .padding(.top, 4)
    }
}

/// "…" label sized like a text label so the menu bezel matches neighbouring push buttons.
private struct EllipsisLabel: View {
    var body: some View {
        // A zero-width text keeps the label at body line height; the bare SF Symbol is shorter.
        HStack(spacing: 0) {
            Image(systemName: "ellipsis")
            Text("\u{200B}")
        }
    }
}

private extension View {
    func moreMenuStyle() -> some View {
        self
            .menuStyle(.button)
            .buttonStyle(.bordered)
            .menuIndicator(.hidden)
            .fixedSize()
    }
}

// MARK: - Sync provenance

/// Small tag on items that were added by GitHub sync rather than by the user.
private struct SyncBadge: View {
    var body: some View {
        Label(L("settings.sync.badge"), systemImage: "arrow.down.circle")
            .labelStyle(.titleAndIcon)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.quaternary, in: Capsule())
            .help(L("settings.sync.badgeHelp"))
    }
}

/// Lists what GitHub sync added to one list, with undo / remove, plus items the user removed
/// that sync won't add back. Items the user added themselves never appear here.
private struct SyncedItemsSheet: View {
    @ObservedObject var appState: AppState
    let list: CommunityList
    let title: String

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var isConfirmingRemoveAll = false

    private func filtered(_ items: [AppState.SyncedItem]) -> [AppState.SyncedItem] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return items }
        return items.filter { $0.title.localizedCaseInsensitiveContains(q) || $0.subtitle.localizedCaseInsensitiveContains(q) }
    }

    var body: some View {
        let synced = appState.syncedItems(in: list)
        let hidden = appState.hiddenItems(in: list)

        VStack(spacing: 0) {
            Form {
                Section {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(Color.blue.gradient, in: RoundedRectangle(cornerRadius: 8))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(title).font(.headline)
                            Text(L("settings.sync.sheet.message"))
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, 4)
                    if synced.count + hidden.count > 12 {
                        TextField(L("settings.sync.search"), text: $query)
                    }
                }

                Section {
                    if synced.isEmpty {
                        Text(L("settings.sync.sheet.emptySynced"))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(filtered(synced)) { item in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title).fontWeight(.medium)
                                    if !item.subtitle.isEmpty {
                                        Text(item.subtitle).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                if item.isFromLastSync {
                                    Text(L("settings.sync.lastSyncTag"))
                                        .font(.caption2)
                                        .foregroundStyle(.blue)
                                }
                                Button(role: .destructive) {
                                    appState.removeSyncedItems([item.id], in: list)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.borderless)
                                .help(L("settings.common.delete"))
                            }
                        }
                    }
                } header: {
                    Text(L("settings.sync.sheet.synced", synced.count))
                } footer: {
                    HStack {
                        Spacer()
                        Button(L("settings.sync.undoLast")) { appState.undoLastSync(list) }
                            .disabled(!appState.canUndoLastSync(list))
                        Button(L("settings.sync.removeAll"), role: .destructive) { isConfirmingRemoveAll = true }
                            .disabled(synced.isEmpty)
                    }
                    .padding(.top, 4)
                }

                Section {
                    if hidden.isEmpty {
                        Text(L("settings.sync.sheet.emptyHidden"))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(filtered(hidden)) { item in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                    if !item.subtitle.isEmpty {
                                        Text(item.subtitle).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Button(L("settings.sync.allowAgain")) {
                                    appState.allowAgain([item.id], in: list)
                                }
                            }
                        }
                    }
                } header: {
                    Text(L("settings.sync.sheet.hidden", hidden.count))
                } footer: {
                    Text(L("settings.sync.sheet.hiddenFooter"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack(spacing: 8) {
                if let status = appState.syncStatus[list] {
                    Text(status)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer()
                Button(L("settings.sync.done")) { dismiss() }
                    .keyboardShortcut(.defaultAction)
                    .controlSize(.large)
            }
            .padding(20)
        }
        .frame(width: 520, height: 560)
        .confirmationDialog(L("settings.sync.removeAllConfirm.title"), isPresented: $isConfirmingRemoveAll) {
            Button(L("settings.sync.removeAll"), role: .destructive) { appState.removeAllSyncedItems(in: list) }
        } message: {
            Text(L("settings.sync.removeAllConfirm.message", synced.count))
        }
    }
}

// MARK: - Sheets

/// Dialog layout modelled on System Settings sheets (e.g. "Add a Wi‑Fi Network Profile"):
/// icon + title + explanation and the fields in one card, Cancel / OK at the bottom right.
private struct SettingsSheet<Fields: View>: View {
    let title: String
    let message: String
    let systemImage: String
    let tint: Color
    let confirmTitle: String
    let canConfirm: Bool
    let onConfirm: () -> Void
    @ViewBuilder let fields: () -> Fields

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: systemImage)
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(tint.gradient, in: RoundedRectangle(cornerRadius: 8))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(title)
                                .font(.headline)
                            Text(message)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, 4)

                    fields()
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            .fixedSize(horizontal: false, vertical: true)

            Divider()

            HStack(spacing: 10) {
                Spacer()
                Button(L("settings.common.cancel")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .controlSize(.large)
                Button(confirmTitle) {
                    onConfirm()
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .controlSize(.large)
                .disabled(!canConfirm)
            }
            .padding(20)
        }
        .frame(width: 460)
    }
}

private struct AddAppSheet: View {
    struct Style {
        let title: String
        let message: String
        let systemImage: String
        let tint: Color
        let namePlaceholder: String
        let bundlePlaceholder: String
    }

    let style: Style
    let existingIDs: Set<String>
    let onAdd: (_ id: String, _ name: String) -> Void

    @State private var bundleID = ""
    @State private var name = ""

    private var trimmedID: String { bundleID.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        SettingsSheet(
            title: style.title,
            message: style.message,
            systemImage: style.systemImage,
            tint: style.tint,
            confirmTitle: L("settings.common.add"),
            canConfirm: !trimmedID.isEmpty && !existingIDs.contains(trimmedID),
            onConfirm: { onAdd(trimmedID, name) }
        ) {
            LabeledContent(L("settings.addApp.application")) {
                Button(L("settings.addApp.choose"), action: chooseApplication)
            }
            TextField(L("settings.addApp.bundleID"), text: $bundleID, prompt: Text(style.bundlePlaceholder))
            TextField(L("settings.addApp.displayName"), text: $name, prompt: Text(style.namePlaceholder))
            if existingIDs.contains(trimmedID) {
                Text(L("settings.addApp.duplicate"))
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    private func chooseApplication() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.prompt = L("settings.addApp.panelPrompt")
        guard panel.runModal() == .OK, let url = panel.url,
              let identifier = Bundle(url: url)?.bundleIdentifier else { return }
        bundleID = identifier
        name = FileManager.default.displayName(atPath: url.path)
            .replacingOccurrences(of: ".app", with: "")
    }
}

private struct AddMacroSheet: View {
    let existingTriggers: Set<String>
    let onAdd: (_ trigger: String, _ replacement: String) -> Void

    @State private var trigger = ""
    @State private var replacement = ""

    private var trimmedTrigger: String { trigger.trimmingCharacters(in: .whitespaces) }
    private var trimmedReplacement: String { replacement.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        SettingsSheet(
            title: L("settings.addMacro.title"),
            message: L("settings.addMacro.message"),
            systemImage: "text.badge.plus",
            tint: .purple,
            confirmTitle: existingTriggers.contains(trimmedTrigger) ? L("settings.common.replace") : L("settings.common.add"),
            canConfirm: !trimmedTrigger.isEmpty && !trimmedReplacement.isEmpty,
            onConfirm: { onAdd(trimmedTrigger, trimmedReplacement) }
        ) {
            TextField(L("settings.addMacro.trigger"), text: $trigger, prompt: Text("vn"))
            TextField(L("settings.addMacro.replacement"), text: $replacement, prompt: Text(L("settings.addMacro.replacementPlaceholder")))
            if existingTriggers.contains(trimmedTrigger) {
                Text(L("settings.addMacro.duplicate", trimmedTrigger))
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }
}

private struct AddRemapRuleSheet: View {
    enum Target: Hashable { case key, shortcut }

    let existingRules: [KeyRemapRule]
    var editing: KeyRemapRule?
    var onBeginCapture: () -> Void = {}
    var onEndCapture: () -> Void = {}
    var onBeginShortcutCapture: (@escaping (UInt16, UInt64) -> Void) -> Bool = { _ in false }
    var onEndShortcutCapture: () -> Void = {}
    let onAdd: (KeyRemapRule) -> Void

    @State private var from: HIDKey = .capsLock
    @State private var to: HIDKey = .escape
    @State private var target: Target = .key
    @State private var shortcutKey: HIDKey = .keyboard(0x2C) // Space
    @State private var shortcutModifiers: UInt64 = KeyShortcut.commandFlag
    @State private var captureNote: String?
    @StateObject private var fromRecorder = KeyPressRecorder()
    @StateObject private var shortcutRecorder = KeyPressRecorder()

    init(
        existingRules: [KeyRemapRule],
        editing: KeyRemapRule? = nil,
        onBeginCapture: @escaping () -> Void = {},
        onEndCapture: @escaping () -> Void = {},
        onBeginShortcutCapture: @escaping (@escaping (UInt16, UInt64) -> Void) -> Bool = { _ in false },
        onEndShortcutCapture: @escaping () -> Void = {},
        onAdd: @escaping (KeyRemapRule) -> Void
    ) {
        self.existingRules = existingRules
        self.editing = editing
        self.onBeginCapture = onBeginCapture
        self.onEndCapture = onEndCapture
        self.onBeginShortcutCapture = onBeginShortcutCapture
        self.onEndShortcutCapture = onEndShortcutCapture
        self.onAdd = onAdd
        if let rule = editing {
            _from = State(initialValue: rule.from)
            if let shortcut = rule.shortcut {
                _target = State(initialValue: .shortcut)
                _shortcutKey = State(initialValue: MacKeyTable.appleKey(forKeyCode: shortcut.keyCode) ?? .keyboard(0x2C))
                _shortcutModifiers = State(initialValue: shortcut.modifiers)
            } else {
                _to = State(initialValue: rule.to)
            }
        }
    }

    private var replacesExisting: Bool {
        existingRules.contains { $0.from == from && $0.id != editing?.id }
    }
    private var isSameKey: Bool { target == .key && from == to }
    private var canConfirm: Bool {
        switch target {
        case .key: return from != to
        case .shortcut: return shortcut != nil
        }
    }

    private var shortcut: KeyShortcut? {
        guard let code = MacKeyTable.keyCode(for: shortcutKey), !MacKeyTable.isModifier(keyCode: code) else { return nil }
        return KeyShortcut(keyCode: code, modifiers: shortcutModifiers)
    }

    private func modifierBinding(_ flag: UInt64) -> Binding<Bool> {
        Binding(
            get: { shortcutModifiers & flag != 0 },
            set: { on in shortcutModifiers = on ? (shortcutModifiers | flag) : (shortcutModifiers & ~flag) }
        )
    }

    var body: some View {
        SettingsSheet(
            title: editing == nil ? L("settings.addRemap.title") : L("settings.addRemap.editTitle"),
            message: L("settings.addRemap.message"),
            systemImage: "keyboard.fill",
            tint: .teal,
            confirmTitle: replacesExisting ? L("settings.common.replace")
                : (editing == nil ? L("settings.common.add") : L("settings.addRemap.save")),
            canConfirm: canConfirm && !fromRecorder.isRecording && !shortcutRecorder.isRecording,
            onConfirm: {
                let id = editing?.id ?? UUID()
                if target == .shortcut, let shortcut {
                    onAdd(KeyRemapRule(id: id, from: from, shortcut: shortcut))
                } else {
                    onAdd(KeyRemapRule(id: id, from: from, to: to))
                }
            }
        ) {
            HStack {
                KeyPicker(title: L("settings.addRemap.fromKey"), selection: $from)
                RecordKeyButton(isRecording: fromRecorder.isRecording, idleTitle: L("settings.addRemap.pressKey")) {
                    toggleFromRecording()
                }
            }
            if let captureNote {
                Text(captureNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Picker(L("settings.addRemap.targetKind"), selection: $target) {
                Text(L("settings.addRemap.targetKey")).tag(Target.key)
                Text(L("settings.addRemap.targetShortcut")).tag(Target.shortcut)
            }
            .pickerStyle(.segmented)

            switch target {
            case .key:
                KeyPicker(title: L("settings.addRemap.toKey"), selection: $to)
            case .shortcut:
                LabeledContent(L("settings.addRemap.shortcut")) {
                    HStack {
                        if let shortcut {
                            ShortcutKeycaps(shortcut: shortcut)
                        } else {
                            Text("—").foregroundStyle(.secondary)
                        }
                        RecordKeyButton(
                            isRecording: shortcutRecorder.isRecording,
                            idleTitle: L("settings.addRemap.recordShortcut")
                        ) {
                            toggleShortcutRecording()
                        }
                    }
                }
                LabeledContent(L("settings.addRemap.modifiers")) {
                    HStack(spacing: 6) {
                        Toggle("⌃", isOn: modifierBinding(KeyShortcut.controlFlag))
                        Toggle("⌥", isOn: modifierBinding(KeyShortcut.optionFlag))
                        Toggle("⇧", isOn: modifierBinding(KeyShortcut.shiftFlag))
                        Toggle("⌘", isOn: modifierBinding(KeyShortcut.commandFlag))
                    }
                    .toggleStyle(.button)
                }
                KeyPicker(title: L("settings.addRemap.shortcutKey"), selection: $shortcutKey)
                Text(L("settings.addRemap.shortcutNote"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if isSameKey {
                Text(L("settings.addRemap.sameKey"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if replacesExisting {
                Text(L("settings.addRemap.duplicate"))
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .onDisappear {
            fromRecorder.stop()
            shortcutRecorder.stop()
        }
    }

    private func toggleFromRecording() {
        if fromRecorder.isRecording {
            fromRecorder.stop()
            return
        }
        shortcutRecorder.stop()
        captureNote = nil
        fromRecorder.start(mode: .singleKey, onStart: onBeginCapture, onFinish: onEndCapture) { code, _ in
            if let key = MacKeyTable.hidKey(forKeyCode: code) {
                from = key
                if key == .printScreen || key == .scrollLock || key == .pause || key == .insert || key == .application {
                    captureNote = L("settings.addRemap.ambiguousKey")
                }
            } else {
                captureNote = L("settings.addRemap.unknownKey", Int(code))
            }
        }
    }

    private func toggleShortcutRecording() {
        if shortcutRecorder.isRecording {
            shortcutRecorder.stop()
            return
        }
        fromRecorder.stop()
        let recorder = shortcutRecorder
        let apply: (UInt16, UInt64) -> Void = { code, modifiers in
            guard recorder.isRecording else { return }
            if let key = MacKeyTable.appleKey(forKeyCode: code) {
                shortcutKey = key
                shortcutModifiers = modifiers & KeyShortcut.allFlags
            }
            recorder.stop()
        }
        // The event tap sees system shortcuts (⇧⌘4…) first; the in-app monitor is the fallback.
        recorder.start(
            mode: .shortcut,
            onStart: { _ = onBeginShortcutCapture { code, flags in apply(code, flags) } },
            onFinish: onEndShortcutCapture
        ) { code, flags in
            var modifiers: UInt64 = 0
            if flags.contains(.command) { modifiers |= KeyShortcut.commandFlag }
            if flags.contains(.option) { modifiers |= KeyShortcut.optionFlag }
            if flags.contains(.control) { modifiers |= KeyShortcut.controlFlag }
            if flags.contains(.shift) { modifiers |= KeyShortcut.shiftFlag }
            apply(code, modifiers)
        }
    }
}
