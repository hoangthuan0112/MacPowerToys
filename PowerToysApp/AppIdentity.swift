import Foundation

/// Which build this is, for what the user sees: "Mac PowerToys", or
/// "Mac PowerToys Dev" for the development build (PhotonixEdition/project.dev.yml),
/// whose windows would otherwise look exactly like the installed release's.
enum AppIdentity {
    static let devBundleID = "com.macpowertoys.app.dev"
    static let isDevBuild = Bundle.main.bundleIdentifier == devBundleID

    /// The app's name as shown in its popover and Settings.
    static let displayName =
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String) ?? "Mac PowerToys"

    /// The Settings window's title, with "Dev" in the development build.
    static var settingsWindowTitle: String {
        isDevBuild ? "\(L("settings.window.title")) (Dev)" : L("settings.window.title")
    }
}
