import SwiftUI
import PowerToysCore

enum SettingsSection: String, CaseIterable, Identifiable {
    case keyboard
    case mouse
    case macros
    case excludedApps
    case gameMode

    var id: String { rawValue }

    var title: String {
        switch self {
        case .keyboard: return "Bộ gõ Tiếng Việt"
        case .mouse: return "Chuột"
        case .macros: return "Gõ tắt (Macro)"
        case .excludedApps: return "Loại trừ App"
        case .gameMode: return "Game Mode"
        }
    }

    var systemImage: String {
        switch self {
        case .keyboard: return "keyboard"
        case .mouse: return "computermouse.fill"
        case .macros: return "text.badge.plus"
        case .excludedApps: return "app.badge.checkmark"
        case .gameMode: return "gamecontroller.fill"
        }
    }

    var badgeColor: Color {
        switch self {
        case .keyboard: return .blue
        case .mouse: return .orange
        case .macros: return .purple
        case .excludedApps: return .green
        case .gameMode: return .pink
        }
    }
}

struct SettingsView: View {
    @ObservedObject var appState: AppState
    @State private var selectedSection: SettingsSection = .keyboard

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
                case .keyboard:
                    KeyboardSettingsTab(appState: appState)
                case .mouse:
                    MouseSettingsTab(appState: appState)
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
            Toggle("Bật gõ Tiếng Việt", isOn: $appState.isVietnameseEnabled)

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

            Picker("Đặt dấu", selection: $appState.toneStyle) {
                ForEach(TonePlacementStyle.allCases, id: \.self) { style in
                    Text(style.displayName).tag(style)
                }
            }

            if appState.inputMethod == .custom {
                Section("Phím tự định nghĩa") {
                    HStack {
                        CustomKeyField(title: "Sắc", text: $appState.customKeyMapping.acute)
                        CustomKeyField(title: "Huyền", text: $appState.customKeyMapping.grave)
                        CustomKeyField(title: "Hỏi", text: $appState.customKeyMapping.hook)
                        CustomKeyField(title: "Ngã", text: $appState.customKeyMapping.tilde)
                        CustomKeyField(title: "Nặng", text: $appState.customKeyMapping.dot)
                        CustomKeyField(title: "Xóa", text: $appState.customKeyMapping.removeTone)
                    }
                    HStack {
                        CustomKeyField(title: "Mũ (^)", text: $appState.customKeyMapping.circumflex)
                        CustomKeyField(title: "Móc", text: $appState.customKeyMapping.horn)
                        CustomKeyField(title: "Trăng", text: $appState.customKeyMapping.breve)
                        CustomKeyField(title: "Đ", text: $appState.customKeyMapping.dStroke)
                    }
                }
            }

            Toggle("Bật gõ tắt (Macro)", isOn: $appState.macrosEnabled)

            Section("Quyền hệ thống (Accessibility)") {
                HStack {
                    Image(systemName: appState.hasAccessibilityPermission ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(appState.hasAccessibilityPermission ? .green : .orange)
                    Text(appState.hasAccessibilityPermission ? "Đã cấp quyền Trợ năng" : "Cần cấp quyền Trợ năng cho Phím & Chuột")
                    Spacer()
                    Button(appState.hasAccessibilityPermission ? "Kiểm tra lại" : "Cấp quyền...") {
                        appState.refreshAccessibilityAndHook(prompt: !appState.hasAccessibilityPermission)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct GameModeTab: View {
    @ObservedObject var appState: AppState
    @State private var bundleID = ""
    @State private var appName = ""

    var body: some View {
        Form {
            Section {
                Toggle("Bật Game Mode (tự bật Tiếng Việt khi nhấn Enter mở chat)", isOn: $appState.gameModeEnabled)
                Text("Khi đang chơi các game bên dưới, bộ gõ tự tắt để phím skill (W, R, D, F...) hoạt động bình thường. Nhấn Enter để bật Tiếng Việt khi chat, và Enter hoặc Esc để tắt lại.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Thêm ứng dụng Game") {
                TextField("Bundle ID (vd: com.riotgames.LeagueofLegends.GameClient)", text: $bundleID)
                TextField("Tên game (tùy chọn)", text: $appName)
                HStack {
                    Button("Khôi phục mặc định") {
                        appState.gameApps = SharedSettingsStore.defaultGameApps
                    }
                    Spacer()
                    Button("Thêm") {
                        let id = bundleID.trimmingCharacters(in: .whitespaces)
                        guard !id.isEmpty, !appState.gameApps.contains(where: { $0.id == id }) else { return }
                        let name = appName.trimmingCharacters(in: .whitespaces)
                        appState.gameApps.append(ExcludedApp(id: id, name: name.isEmpty ? id : name))
                        bundleID = ""
                        appName = ""
                    }
                    .disabled(bundleID.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }

            Section("Danh sách Game áp dụng") {
                if appState.gameApps.isEmpty {
                    Text("Chưa có game nào được thêm")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(appState.gameApps) { app in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.name).fontWeight(.medium)
                                Text(app.id).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                appState.gameApps.removeAll { $0.id == app.id }
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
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
            Section("Cuộn chuột ngoài (External Mouse)") {
                Toggle("Cuộn mượt chuột ngoài (Smooth Scrolling)", isOn: $appState.smoothScrollingEnabled)
                Toggle("Đảo chiều cuộn chuột ngoài (giữ nguyên Trackpad)", isOn: $appState.reverseMouseScroll)

                HStack {
                    Text("Tốc độ cuộn: \(String(format: "%.2fx", appState.mouseScrollSpeed))")
                    Slider(value: $appState.mouseScrollSpeed, in: 0.25...3.0, step: 0.25)
                }
            }

            Section("Nút phụ trên chuột") {
                Toggle("Gán nút hông (Back / Forward) thành Cmd+[ và Cmd+]", isOn: $appState.mouseButtonBackForward)
            }
        }
        .formStyle(.grouped)
    }
}

private struct GameModeTab: View {
    @ObservedObject var appState: AppState
    @State private var bundleID = ""
    @State private var appName = ""

    var body: some View {
        Form {
            Section {
                Toggle("Bật Game Mode (tự bật Tiếng Việt khi nhấn Enter mở chat)", isOn: $appState.gameModeEnabled)
                Text("Khi đang chơi các game bên dưới, bộ gõ tự tắt để phím skill (W, R, D, F...) hoạt động bình thường. Nhấn Enter để bật Tiếng Việt khi chat, và Enter hoặc Esc để tắt lại.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Thêm ứng dụng Game") {
                TextField("Bundle ID (vd: com.riotgames.LeagueofLegends.GameClient)", text: $bundleID)
                TextField("Tên game (tùy chọn)", text: $appName)
                HStack {
                    Button("Khôi phục mặc định") {
                        appState.gameApps = SharedSettingsStore.defaultGameApps
                    }
                    Spacer()
                    Button("Thêm") {
                        let id = bundleID.trimmingCharacters(in: .whitespaces)
                        guard !id.isEmpty, !appState.gameApps.contains(where: { $0.id == id }) else { return }
                        let name = appName.trimmingCharacters(in: .whitespaces)
                        appState.gameApps.append(ExcludedApp(id: id, name: name.isEmpty ? id : name))
                        bundleID = ""
                        appName = ""
                    }
                    .disabled(bundleID.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }

            Section("Danh sách Game áp dụng") {
                if appState.gameApps.isEmpty {
                    Text("Chưa có game nào được thêm")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(appState.gameApps) { app in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.name).fontWeight(.medium)
                                Text(app.id).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                appState.gameApps.removeAll { $0.id == app.id }
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct MacrosSettingsTab: View {
    @ObservedObject var appState: AppState
    @State private var newTrigger = ""
    @State private var newReplacement = ""

    var body: some View {
        Form {
            Section("Thêm từ gõ tắt") {
                TextField("Từ viết tắt (vd: vn)", text: $newTrigger)
                TextField("Thay thế bằng (vd: Việt Nam)", text: $newReplacement)
                HStack {
                    Spacer()
                    Button("Thêm") {
                        let trigger = newTrigger.trimmingCharacters(in: .whitespaces)
                        let replacement = newReplacement.trimmingCharacters(in: .whitespaces)
                        guard !trigger.isEmpty, !replacement.isEmpty else { return }
                        appState.macros.append(MacroEntry(trigger: trigger, replacement: replacement))
                        newTrigger = ""
                        newReplacement = ""
                    }
                    .disabled(newTrigger.trimmingCharacters(in: .whitespaces).isEmpty || newReplacement.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }

            Section("Danh sách gõ tắt") {
                if appState.macros.isEmpty {
                    Text("Chưa có từ gõ tắt nào")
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
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct GameModeTab: View {
    @ObservedObject var appState: AppState
    @State private var bundleID = ""
    @State private var appName = ""

    var body: some View {
        Form {
            Section {
                Toggle("Bật Game Mode (tự bật Tiếng Việt khi nhấn Enter mở chat)", isOn: $appState.gameModeEnabled)
                Text("Khi đang chơi các game bên dưới, bộ gõ tự tắt để phím skill (W, R, D, F...) hoạt động bình thường. Nhấn Enter để bật Tiếng Việt khi chat, và Enter hoặc Esc để tắt lại.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Thêm ứng dụng Game") {
                TextField("Bundle ID (vd: com.riotgames.LeagueofLegends.GameClient)", text: $bundleID)
                TextField("Tên game (tùy chọn)", text: $appName)
                HStack {
                    Button("Khôi phục mặc định") {
                        appState.gameApps = SharedSettingsStore.defaultGameApps
                    }
                    Spacer()
                    Button("Thêm") {
                        let id = bundleID.trimmingCharacters(in: .whitespaces)
                        guard !id.isEmpty, !appState.gameApps.contains(where: { $0.id == id }) else { return }
                        let name = appName.trimmingCharacters(in: .whitespaces)
                        appState.gameApps.append(ExcludedApp(id: id, name: name.isEmpty ? id : name))
                        bundleID = ""
                        appName = ""
                    }
                    .disabled(bundleID.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }

            Section("Danh sách Game áp dụng") {
                if appState.gameApps.isEmpty {
                    Text("Chưa có game nào được thêm")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(appState.gameApps) { app in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.name).fontWeight(.medium)
                                Text(app.id).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                appState.gameApps.removeAll { $0.id == app.id }
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct ExcludedAppsTab: View {
    @ObservedObject var appState: AppState
    @State private var bundleID = ""
    @State private var appName = ""

    var body: some View {
        Form {
            Section("Thêm ứng dụng loại trừ") {
                TextField("Bundle ID (vd: com.microsoft.VSCode)", text: $bundleID)
                TextField("Tên hiển thị (tùy chọn)", text: $appName)
                HStack {
                    Button("Khôi phục mặc định") {
                        appState.excludedApps = SharedSettingsStore.defaultExcludedApps
                    }
                    Spacer()
                    Button("Thêm") {
                        let id = bundleID.trimmingCharacters(in: .whitespaces)
                        guard !id.isEmpty, !appState.excludedApps.contains(where: { $0.id == id }) else { return }
                        let name = appName.trimmingCharacters(in: .whitespaces)
                        appState.excludedApps.append(ExcludedApp(id: id, name: name.isEmpty ? id : name))
                        bundleID = ""
                        appName = ""
                    }
                    .disabled(bundleID.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }

            Section("Ứng dụng đang loại trừ") {
                if appState.excludedApps.isEmpty {
                    Text("Chưa có ứng dụng nào bị loại trừ")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(appState.excludedApps) { app in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.name).fontWeight(.medium)
                                Text(app.id).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                appState.excludedApps.removeAll { $0.id == app.id }
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct GameModeTab: View {
    @ObservedObject var appState: AppState
    @State private var bundleID = ""
    @State private var appName = ""

    var body: some View {
        Form {
            Section {
                Toggle("Bật Game Mode (tự bật Tiếng Việt khi nhấn Enter mở chat)", isOn: $appState.gameModeEnabled)
                Text("Khi đang chơi các game bên dưới, bộ gõ tự tắt để phím skill (W, R, D, F...) hoạt động bình thường. Nhấn Enter để bật Tiếng Việt khi chat, và Enter hoặc Esc để tắt lại.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Thêm ứng dụng Game") {
                TextField("Bundle ID (vd: com.riotgames.LeagueofLegends.GameClient)", text: $bundleID)
                TextField("Tên game (tùy chọn)", text: $appName)
                HStack {
                    Button("Khôi phục mặc định") {
                        appState.gameApps = SharedSettingsStore.defaultGameApps
                    }
                    Spacer()
                    Button("Thêm") {
                        let id = bundleID.trimmingCharacters(in: .whitespaces)
                        guard !id.isEmpty, !appState.gameApps.contains(where: { $0.id == id }) else { return }
                        let name = appName.trimmingCharacters(in: .whitespaces)
                        appState.gameApps.append(ExcludedApp(id: id, name: name.isEmpty ? id : name))
                        bundleID = ""
                        appName = ""
                    }
                    .disabled(bundleID.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }

            Section("Danh sách Game áp dụng") {
                if appState.gameApps.isEmpty {
                    Text("Chưa có game nào được thêm")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(appState.gameApps) { app in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.name).fontWeight(.medium)
                                Text(app.id).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                appState.gameApps.removeAll { $0.id == app.id }
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}
