import AppKit

/// Running "Mac PowerToys Dev" (PhotonixEdition/project.dev.yml) beside the release.
///
/// Both builds would otherwise handle every keystroke and scroll: text typed
/// twice, a reversed scroll reversed back, two sets of keyboard mappings. So
/// only one of them handles keyboard and mouse at a time. The development
/// build decides, with "Handle keyboard & mouse" in its popover
/// (`devHandlesInput`, on by default), and tells the release through
/// distributed notifications; the release pauses its event tap and keyboard
/// mappings meanwhile (`isPausedForDevBuild`), and resumes when the
/// development build lets go or quits. Their settings are already apart
/// (`MPTSettingsSuite`).
extension AppState {
    static let devBundleID = AppIdentity.devBundleID
    static let devHandlesInputKey = "MPTDevHandlesInput"
    // Distinct names instead of userInfo, which the App Sandbox strips.
    private static let devTookInput = Notification.Name("com.macpowertoys.dev.tookInput")
    private static let devReleasedInput = Notification.Name("com.macpowertoys.dev.releasedInput")
    private static let releaseAsksDev = Notification.Name("com.macpowertoys.release.asksDev")

    var isDevBuild: Bool { AppIdentity.isDevBuild }

    /// True while this app leaves keyboard and mouse to the other build.
    var isInputSuspended: Bool { isDevBuild ? !devHandlesInput : isPausedForDevBuild }

    func setUpDevBuildCoordination() {
        let center = DistributedNotificationCenter.default()
        if isDevBuild {
            // A release that starts after this build asks who handles input.
            devBuildObservers.append(center.addObserver(forName: Self.releaseAsksDev, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.announceDevInput() }
            })
            devBuildObservers.append(NotificationCenter.default.addObserver(
                forName: NSApplication.willTerminateNotification, object: nil, queue: .main
            ) { _ in
                DistributedNotificationCenter.default().postNotificationName(
                    Self.devReleasedInput, object: nil, userInfo: nil, deliverImmediately: true)
            })
            announceDevInput()
        } else {
            devBuildObservers.append(center.addObserver(forName: Self.devTookInput, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.setPausedForDevBuild(true) }
            })
            devBuildObservers.append(center.addObserver(forName: Self.devReleasedInput, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.setPausedForDevBuild(false) }
            })
            // If the development build crashes, it never says it let go.
            devBuildObservers.append(NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
            ) { [weak self] note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                guard app?.bundleIdentifier == Self.devBundleID else { return }
                MainActor.assumeIsolated { self?.setPausedForDevBuild(false) }
            })
            if !NSRunningApplication.runningApplications(withBundleIdentifier: Self.devBundleID).isEmpty {
                center.postNotificationName(Self.releaseAsksDev, object: nil, userInfo: nil, deliverImmediately: true)
            }
        }
    }

    /// The development build's switch changed.
    func devInputOwnershipChanged() {
        applyInputOwnership()
        announceDevInput()
    }

    /// The development build takes over only once it can: without Accessibility
    /// it has no event tap, and a paused release would leave nobody typing.
    private var devTakesInput: Bool { devHandlesInput && hasAccessibilityPermission }

    /// Tells the release who handles input. Also called when Accessibility is
    /// granted or revoked (refreshAccessibilityAndHook).
    func announceDevInput() {
        guard isDevBuild else { return }
        DistributedNotificationCenter.default().postNotificationName(
            devTakesInput ? Self.devTookInput : Self.devReleasedInput,
            object: nil, userInfo: nil, deliverImmediately: true)
        // The release clears its keyboard mappings when it pauses, which may come
        // after this build set its own: set them again once it has.
        if devTakesInput {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                MainActor.assumeIsolated { self?.applyKeyboardRemap() }
            }
        }
    }

    private func setPausedForDevBuild(_ paused: Bool) {
        guard isPausedForDevBuild != paused else { return }
        isPausedForDevBuild = paused
        applyInputOwnership()
    }

    private func applyInputOwnership() {
        refreshAccessibilityAndHook()
        applyKeyboardRemap()
    }
}
