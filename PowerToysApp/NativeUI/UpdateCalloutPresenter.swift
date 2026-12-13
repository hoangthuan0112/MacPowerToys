/// Shows the update card at the menu bar icon (UpdateCallout).
///
/// This edition has no Sparkle, so an update never becomes ready and there is nothing
/// to show; the Photonix edition draws the card with PhotonixUI's spotlight panel.
@MainActor
enum UpdateCalloutPresenter {
    static func present(appState: AppState, version: String,
                        onUpdate: @escaping @MainActor @Sendable () -> Void) {}
}
