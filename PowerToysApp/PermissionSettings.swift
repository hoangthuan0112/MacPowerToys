import AppKit

/// Where macOS keeps the permission the event tap needs, by macOS version.
///
/// Up to macOS 26 it is Privacy & Security > Accessibility. macOS 27 has no
/// Accessibility list there: the same permission is "Device Control and Data
/// Access", and the same settings URL opens it (checked on macOS 27.2). Users
/// who were told "Accessibility" went looking for a page that no longer
/// exists and toggled other permissions, so the app names the page macOS shows.
enum PermissionSettings {
    static var usesDeviceControlPage: Bool {
        ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 27
    }

    /// The page's name as this macOS shows it.
    static var pageName: String {
        L(usesDeviceControlPage ? "permission.page.deviceControl" : "permission.page.accessibility")
    }

    /// "Privacy & Security > <page>", for telling the user where to go.
    static var pagePath: String { L("permission.page.path", pageName) }

    private static let pageURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!

    /// Opens the page itself, with the app's switch on it.
    static func open() {
        NSWorkspace.shared.open(pageURL)
    }
}

extension AppState {
    private static let askedForPermissionKey = "MPTAskedForAccessibility"

    /// The permission warning's action: opens the page where the app's switch is.
    /// The first time, macOS's own prompt also runs, because that is what puts
    /// the app on the page's list.
    func requestAccessibilityPermission() {
        let defaults = UserDefaults.standard
        let firstTime = !defaults.bool(forKey: Self.askedForPermissionKey)
        defaults.set(true, forKey: Self.askedForPermissionKey)
        refreshAccessibilityAndHook(prompt: firstTime)
        if !hasAccessibilityPermission { PermissionSettings.open() }
    }
}
