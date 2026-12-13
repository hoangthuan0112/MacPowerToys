import AppKit
import Foundation
#if canImport(Sparkle)
import Sparkle
#endif

/// In-app updates through Sparkle, for the build distributed outside the Mac App Store.
///
/// Only that build links Sparkle (PhotonixEdition/project.direct.yml). The App Store build
/// must update through the App Store (guideline 2.4.5(vii)) and the native edition is not
/// released, so neither links it and `isAvailable` is false there.
///
/// The feed is the `appcast.xml` asset of the latest GitHub release (`SUFeedURL`), and each
/// update is checked against the EdDSA public key in `SUPublicEDKey`; Scripts/release.sh
/// writes both.
///
/// Updates download in the background (`SUAutomaticallyUpdate`). Sparkle would install one
/// when the app quits, but a menu bar app rarely quits, so once it is ready the popover
/// shows "Update Now" (`readyVersion`), UpdateCallout points a card at the menu bar icon, and
/// `installAndRelaunch()` installs it now.
@MainActor
final class AppUpdater: NSObject, ObservableObject {
    static let shared = AppUpdater()

    @Published private(set) var automaticallyChecks = false
    /// Whether this Mac also receives beta builds (`MPTBetaFeedURL`), a
    /// setting of this app's own.
    @Published private(set) var receivesBetas = UserDefaults.standard.bool(forKey: AppUpdater.betaKey)
    /// Version of an update that is downloaded and waits to be installed.
    @Published private(set) var readyVersion: String?

    private static let betaKey = "MPTReceiveBetaUpdates"

    #if canImport(Sparkle)
    private var controller: SPUStandardUpdaterController?
    private var installNow: (() -> Void)?
    #endif

    private override init() {
        super.init()
        #if canImport(Sparkle)
        // Sparkle rejects every update without a public key, so a build made before the
        // first release (no key yet) leaves the updater off instead of showing errors.
        let key = (Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String) ?? ""
        guard !key.isEmpty, !key.hasPrefix("$(") else { return }
        let controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self,
                                                      userDriverDelegate: nil)
        self.controller = controller
        // With SUEnableAutomaticChecks in Info.plist, Sparkle does not take its
        // SUAutomaticallyUpdate as the default, and shows its own update window
        // instead of downloading in the background. Turn it on until the user
        // has a setting of their own.
        if UserDefaults.standard.object(forKey: "SUAutomaticallyUpdate") == nil {
            controller.updater.automaticallyDownloadsUpdates = true
        }
        automaticallyChecks = controller.updater.automaticallyChecksForUpdates
        #endif
        #if DEV_BUILD
        simulateDownloadedUpdate()
        #endif
    }

    #if DEV_BUILD
    /// The development build has no Sparkle. To try the update flow in it:
    ///   defaults write com.macpowertoys.app.dev MPTSimulateUpdate 9.9.9
    /// A few seconds after launch that version counts as downloaded; Update Now then
    /// relaunches the app as if it were installed, and the simulation ends.
    private static let simulateKey = "MPTSimulateUpdate"

    private func simulateDownloadedUpdate() {
        guard let version = UserDefaults.standard.string(forKey: Self.simulateKey) else { return }
        UserDefaults.standard.removeObject(forKey: UpdateCallout.shownKey)
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            self?.readyVersion = version
        }
    }

    private func finishSimulatedUpdate() {
        UserDefaults.standard.removeObject(forKey: Self.simulateKey)
        readyVersion = nil
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", Bundle.main.bundlePath]
        try? process.run()
        NSApplication.shared.terminate(nil)
    }
    #endif

    /// True when this build can update itself.
    var isAvailable: Bool {
        #if canImport(Sparkle)
        controller != nil
        #else
        false
        #endif
    }

    /// Checks now and shows Sparkle's window with the result.
    func checkForUpdates() {
        #if canImport(Sparkle)
        controller?.checkForUpdates(nil)
        #endif
    }

    func setAutomaticallyChecks(_ enabled: Bool) {
        #if canImport(Sparkle)
        controller?.updater.automaticallyChecksForUpdates = enabled
        automaticallyChecks = controller?.updater.automaticallyChecksForUpdates ?? false
        #endif
    }

    /// True when this build has a beta feed to switch to.
    var offersBetas: Bool {
        isAvailable && Self.betaFeedURL != nil
    }

    /// Turns the beta channel on or off. Turning it on checks right away, in the
    /// background. Turning it off keeps the installed beta until a release with a
    /// higher build number comes out: Sparkle never installs an older build.
    func setReceivesBetas(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: Self.betaKey)
        receivesBetas = enabled
        #if canImport(Sparkle)
        if enabled { controller?.updater.checkForUpdatesInBackground() }
        #endif
    }

    /// The beta channel's appcast: release.sh keeps the newest build there,
    /// beta or release, so a tester also gets releases made without a beta.
    private static var betaFeedURL: String? {
        let url = Bundle.main.object(forInfoDictionaryKey: "MPTBetaFeedURL") as? String
        guard let url, !url.isEmpty, !url.hasPrefix("$(") else { return nil }
        return url
    }

    /// Installs the downloaded update and relaunches the app.
    func installAndRelaunch() {
        #if DEV_BUILD
        if UserDefaults.standard.string(forKey: Self.simulateKey) != nil {
            finishSimulatedUpdate()
            return
        }
        #endif
        #if canImport(Sparkle)
        guard let installNow else { return }
        self.installNow = nil
        installNow()
        #endif
    }
}

#if canImport(Sparkle)
extension AppUpdater: SPUUpdaterDelegate {
    /// The beta feed when the beta channel is on; otherwise nil, for `SUFeedURL`.
    func feedURLString(for updater: SPUUpdater) -> String? {
        receivesBetas ? Self.betaFeedURL : nil
    }

    /// Sparkle downloaded an update in the background and would install it at quit.
    /// Keeping its install block, and answering yes, lets the user install it right away.
    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
                 immediateInstallationBlock immediateInstallHandler: @escaping () -> Void) -> Bool {
        installNow = immediateInstallHandler
        readyVersion = item.displayVersionString
        return true
    }
}
#endif
