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
                    if appState.isSyncingCommunity {
                        ProgressView().controlSize(.small)
                    }
                    if !appState.communitySyncStatus.isEmpty {
                        Text(appState.communitySyncStatus)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Spacer()
                    Button(L("settings.general.community.syncNow")) {
                        Task { await appState.syncCommunityLists(includeMacroPresets: false) }
                    }
                    .disabled(appState.isSyncingCommunity)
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
                            Image(systemName: "computermouse.fill")
                                .foregroundStyle(.orange)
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

    var body: some View {
        Form {
            Section {
                Toggle(L("settings.extKeyboard.enable"), isOn: $appState.keyboardRemapEnabled)
                Text(L("settings.extKeyboard.description"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if appState.isKarabinerRunning || appState.hasGlobalUserKeyMapping || appState.keyboardRemapStatus != nil {
                Section(L("settings.extKeyboard.warnings.section")) {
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
        }
        .formStyle(.grouped)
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

private struct KeyboardProfileEditor: View {
    @ObservedObject var appState: AppState
    let keyboard: ConnectedKeyboardDevice
    @State private var isAddingRule = false
    @State private var isConfirmingReset = false

    private var profile: KeyboardProfile? { appState.profile(for: keyboard) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "keyboard.fill")
                    .foregroundStyle(.teal)
                VStack(alignment: .leading, spacing: 2) {
                    Text(keyboard.name)
                    Text([keyboard.manufacturer, String(format: "%04X:%04X", keyboard.vendorID, keyboard.productID)]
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
                ForEach(rules) { rule in
                    HStack {
                        Text(rule.from.displayName)
                        Image(systemName: "arrow.right")
                            .foregroundStyle(.secondary)
                        Text(rule.to.displayName)
                        Spacer()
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
                    Button(L("settings.common.restoreDefaults"), role: .destructive) {
                        isConfirmingReset = true
                    }
                    .disabled(profile == nil)
                } label: {
                    EllipsisLabel()
                }
                .moreMenuStyle()
                .help(L("settings.extKeyboard.moreOptions"))

                Button(L("settings.extKeyboard.addRule")) { isAddingRule = true }
            }
        }
        .padding(.vertical, 4)
        .sheet(isPresented: $isAddingRule) {
            AddRemapRuleSheet(existingRules: profile?.rules ?? []) { rule in
                appState.updateProfile(for: keyboard) { profile in
                    profile.rules.removeAll { $0.from == rule.from }
                    profile.rules.append(rule)
                }
            }
        }
        .confirmationDialog(
            L("settings.extKeyboard.resetDialog.title", keyboard.name),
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
        }
    }
}

private struct MacrosSettingsTab: View {
    @ObservedObject var appState: AppState
    @State private var isAdding = false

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
                            Button(role: .destructive) {
                                appState.macros.removeAll { $0.id == macro.id }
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
                    isBusy: appState.isSyncingCommunity,
                    status: appState.communitySyncStatus,
                    onAdd: { isAdding = true }
                ) {
                    Button(L("settings.macros.loadPresets")) {
                        Task { await appState.syncCommunityLists(includeMacroPresets: true) }
                    }
                    .disabled(appState.isSyncingCommunity)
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
                appState.macros.removeAll { $0.trigger == trigger }
                appState.macros.append(MacroEntry(trigger: trigger, replacement: replacement))
            }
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
                defaults: SharedSettingsStore.defaultExcludedApps,
                sheet: .init(
                    title: L("settings.excludedApps.sheet.title"),
                    message: L("settings.excludedApps.sheet.message"),
                    systemImage: "app.badge.checkmark",
                    tint: .green,
                    namePlaceholder: "Visual Studio Code",
                    bundlePlaceholder: "com.microsoft.VSCode"
                ),
                setApps: { appState.excludedApps = $0 }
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
                defaults: SharedSettingsStore.defaultGameApps,
                sheet: .init(
                    title: L("settings.gameMode.sheet.title"),
                    message: L("settings.gameMode.sheet.message"),
                    systemImage: "gamecontroller.fill",
                    tint: .pink,
                    namePlaceholder: "League of Legends",
                    bundlePlaceholder: "com.riotgames.LeagueofLegends.GameClient"
                ),
                setApps: { appState.gameApps = $0 }
            )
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
    let defaults: [ExcludedApp]
    let sheet: AddAppSheet.Style
    let setApps: ([ExcludedApp]) -> Void

    @State private var isAdding = false
    @State private var isConfirmingReset = false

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
                isBusy: appState.isSyncingCommunity,
                status: appState.communitySyncStatus,
                onAdd: { isAdding = true }
            ) {
                Button(L("settings.apps.syncGithub")) {
                    Task { await appState.syncCommunityLists(includeMacroPresets: false) }
                }
                .disabled(appState.isSyncingCommunity)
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
        .confirmationDialog(L("settings.apps.resetDialog.title"), isPresented: $isConfirmingReset) {
            Button(L("settings.common.restore"), role: .destructive) { setApps(defaults) }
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
    let existingRules: [KeyRemapRule]
    let onAdd: (KeyRemapRule) -> Void

    @State private var from: HIDKey = .capsLock
    @State private var to: HIDKey = .escape

    private var replacesExisting: Bool { existingRules.contains { $0.from == from } }

    var body: some View {
        SettingsSheet(
            title: L("settings.addRemap.title"),
            message: L("settings.addRemap.message"),
            systemImage: "keyboard.fill",
            tint: .teal,
            confirmTitle: replacesExisting ? L("settings.common.replace") : L("settings.common.add"),
            canConfirm: from != to,
            onConfirm: { onAdd(KeyRemapRule(from: from, to: to)) }
        ) {
            KeyPicker(title: L("settings.addRemap.fromKey"), selection: $from)
            KeyPicker(title: L("settings.addRemap.toKey"), selection: $to)
            if from == to {
                Text(L("settings.addRemap.sameKey"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if replacesExisting {
                Text(L("settings.addRemap.duplicate"))
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }
}
