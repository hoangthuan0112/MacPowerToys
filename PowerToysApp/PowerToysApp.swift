import SwiftUI
import PowerToysCore

@main
struct PowerToysApp: App {
    @StateObject private var appState = AppState()
    @Environment(\.openWindow) private var openWindow

    init() {
        // Starts Sparkle's scheduled checks at launch, in the build that has it.
        _ = AppUpdater.shared
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarPopoverView(appState: appState) {
                NSApp.setActivationPolicy(.regular)
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "settings")
            }
            .environment(\.locale, appState.effectiveLocale)
        } label: {
            // Each edition draws its own menu bar icon (see MenuBarIcon in its UI folder).
            MenuBarIcon.image
                .accessibilityLabel(appState.isVietnameseEnabled ? L("menubar.accessibility.vi") : L("menubar.accessibility.en"))
        }
        .menuBarExtraStyle(.window)

        Window(AppIdentity.settingsWindowTitle, id: "settings") {
            SettingsView(appState: appState)
                .environment(\.locale, appState.effectiveLocale)
                .onAppear {
                    NSApp.setActivationPolicy(.regular)
                }
                .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { notification in
                    if let window = notification.object as? NSWindow,
                       (window.identifier?.rawValue.contains("settings") == true || window.title == AppIdentity.settingsWindowTitle) {
                        DispatchQueue.main.async {
                            NSApp.setActivationPolicy(.accessory)
                        }
                    }
                }
        }
        .windowResizability(.contentSize)

        Window(L("typingTest.title"), id: "typing-test") {
            TypingTestView(appState: appState)
                .environment(\.locale, appState.effectiveLocale)
        }
        .windowResizability(.contentSize)
    }
}
