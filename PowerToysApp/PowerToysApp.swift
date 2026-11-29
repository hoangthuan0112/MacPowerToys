import SwiftUI
import PowerToysCore

@main
struct PowerToysApp: App {
    @StateObject private var appState = AppState()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        MenuBarExtra {
            Button(appState.isVietnameseEnabled ? "Tắt Tiếng Việt (Đang bật: V)" : "Bật Tiếng Việt (Đang tắt: E)") {
                appState.isVietnameseEnabled.toggle()
            }
            .keyboardShortcut("v", modifiers: [.command, .shift])

            Picker("Kiểu gõ", selection: $appState.inputMethod) {
                ForEach(InputMethod.allCases, id: \.self) { method in
                    Text(method.displayName).tag(method)
                }
            }

            Toggle("Gõ tắt (Macro)", isOn: $appState.macrosEnabled)

            Divider()

            Toggle("Đảo cuộn chuột ngoài", isOn: $appState.reverseMouseScroll)
            Toggle("Nút hông chuột (Back/Forward)", isOn: $appState.mouseButtonBackForward)

            if !appState.hasAccessibilityPermission {
                Divider()
                Button("⚠️ Cấp quyền Trợ năng (Accessibility)...") {
                    appState.refreshAccessibilityAndHook(prompt: true)
                }
            }

            Divider()

            Button("Cài đặt MacPowerToys...") {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "settings")
            }
            .keyboardShortcut(",", modifiers: .command)

            Button("Thoát MacPowerToys") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: .command)
        } label: {
            Image(systemName: appState.isVietnameseEnabled ? "v.square.fill" : "e.square")
                .accessibilityLabel(appState.isVietnameseEnabled ? "MacPowerToys: Tiếng Việt" : "MacPowerToys: Tiếng Anh")
        }

        Window("Cài đặt MacPowerToys", id: "settings") {
            SettingsView(appState: appState)
        }
        .windowResizability(.contentSize)
    }
}
