/// What the edition being built may do.
///
/// The Mac App Store edition (PhotonixEdition) is built with the `APP_STORE`
/// compilation condition. It runs in the App Sandbox, which cannot change the
/// HID event system, so the external keyboard remap (`/usr/bin/hidutil`) is
/// left out of that build entirely, user interface included.
enum AppEdition {
    #if APP_STORE
    static let isAppStore = true
    #else
    static let isAppStore = false
    #endif

    /// Per-keyboard key remapping through `hidutil` (Settings → External Keyboard).
    static let supportsKeyboardRemap = !isAppStore
}
