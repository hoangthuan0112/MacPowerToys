import Combine
import Foundation

/// Points a card at the menu bar icon when an update has been downloaded, so the user
/// learns of it without opening the menu: Sparkle downloads in the background and a
/// menu bar app rarely quits, so the update would otherwise wait unseen.
///
/// Shown once per version (`shownKey`); the menu keeps its "Update Now" row after that.
/// Each edition draws and places the card (`UpdateCalloutPresenter` in its UI folder).
@MainActor
final class UpdateCallout {
    static let shared = UpdateCallout()

    static let shownKey = "MPTUpdateCalloutShownVersion"
    private var appState: AppState?
    private var readyVersion: AnyCancellable?

    /// Starts watching for a downloaded update. Called once, at launch.
    func start(appState: AppState) {
        guard readyVersion == nil else { return }
        self.appState = appState
        readyVersion = AppUpdater.shared.$readyVersion
            .compactMap { $0 }
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] version in self?.show(version) }
    }

    private func show(_ version: String) {
        guard let appState, UserDefaults.standard.string(forKey: Self.shownKey) != version else { return }
        UserDefaults.standard.set(version, forKey: Self.shownKey)
        UpdateCalloutPresenter.present(appState: appState, version: version) {
            AppUpdater.shared.installAndRelaunch()
        }
    }
}
