import SwiftUI
import PowerToysCore

struct SettingsView: View {
    @ObservedObject var appState: AppState

    var body: some View {
        TabView {
            KeyboardSettingsTab(appState: appState)
                .tabItem {
                    Label("Bộ gõ", systemImage: "keyboard")
                }

            MouseSettingsTab(appState: appState)
                .tabItem {
                    Label("Chuột", systemImage: "computermouse")
                }

            MacrosSettingsTab(appState: appState)
                .tabItem {
                    Label("Gõ tắt", systemImage: "text.badge.plus")
                }

            ExcludedAppsTab(appState: appState)
                .tabItem {
                    Label("Loại trừ App", systemImage: "app.badge.checkmark")
                }
        }
        .padding(16)
        .frame(width: 520, height: 390)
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
            .pickerStyle(.segmented)

            Picker("Đặt dấu", selection: $appState.toneStyle) {
                ForEach(TonePlacementStyle.allCases, id: \.self) { style in
                    Text(style.displayName).tag(style)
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

private struct MouseSettingsTab: View {
    @ObservedObject var appState: AppState

    var body: some View {
        Form {
            Section("Cuộn chuột ngoài (External Mouse)") {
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

private struct MacrosSettingsTab: View {
    @ObservedObject var appState: AppState
    @State private var newTrigger = ""
    @State private var newReplacement = ""

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                TextField("Từ viết tắt (vd: vn)", text: $newTrigger)
                    .textFieldStyle(.roundedBorder)
                TextField("Thay thế bằng (vd: Việt Nam)", text: $newReplacement)
                    .textFieldStyle(.roundedBorder)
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

            List {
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
}

private struct ExcludedAppsTab: View {
    @ObservedObject var appState: AppState
    @State private var bundleID = ""
    @State private var appName = ""

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                TextField("Bundle ID (vd: com.microsoft.VSCode)", text: $bundleID)
                    .textFieldStyle(.roundedBorder)
                TextField("Tên app", text: $appName)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 120)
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

            List {
                ForEach(appState.excludedApps) { app in
                    HStack {
                        VStack(alignment: .leading) {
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
}
