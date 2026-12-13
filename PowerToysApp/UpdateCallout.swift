import AppKit
import Combine
import SwiftUI

/// Points a bubble at the menu bar icon when an update has been downloaded, so the
/// user learns of it without opening the menu: Sparkle downloads in the background and
/// a menu bar app rarely quits, so the update would otherwise wait unseen.
///
/// Shown once per version (`shownKey`); the menu keeps its "Update Now" row after that.
/// It closes when the user answers it or opens the menu. Each edition draws the content
/// (`UpdateCalloutView` in its UI folder) inside a `CalloutBubble`.
///
/// A panel of its own rather than an NSPopover: a popover's glass shows what is behind
/// it, so a light one over a dark window turns grey and its text fades, and a popover on
/// the icon's button makes MenuBarExtra open its menu.
@MainActor
final class UpdateCallout: NSObject {
    static let shared = UpdateCallout()

    static let shownKey = "MPTUpdateCalloutShownVersion"
    private var appState: AppState?
    private var readyVersion: AnyCancellable?
    private var panel: NSPanel?
    private var menuObserver: AnyCancellable?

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

    private func show(_ version: String, attempt: Int = 0) {
        guard panel == nil, let appState else { return }
        if UserDefaults.standard.string(forKey: Self.shownKey) == version { return }
        // At launch the icon may not be in the menu bar yet; try again for a little while.
        guard let button = Self.statusItemButton(), let screen = button.window?.screen else {
            if attempt < 20 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                    self?.show(version, attempt: attempt + 1)
                }
            }
            return
        }
        let icon = button.window!.convertToScreen(button.convert(button.bounds, to: nil))

        func content(arrowX: CGFloat) -> UpdateCalloutView {
            UpdateCalloutView(
                appState: appState,
                version: version,
                arrowX: arrowX,
                onRestart: { [weak self] in
                    self?.close()
                    AppUpdater.shared.installAndRelaunch()
                },
                onLater: { [weak self] in self?.close() }
            )
        }
        let host = NSHostingView(rootView: content(arrowX: 0))
        let size = host.fittingSize
        // Centred under the icon, kept on screen; the arrow follows the icon.
        let margin: CGFloat = 8
        let visible = screen.visibleFrame
        let x = min(max(icon.midX - size.width / 2, visible.minX + margin), visible.maxX - margin - size.width)
        let frame = NSRect(x: x, y: icon.minY - size.height - 2, width: size.width, height: size.height)
        host.rootView = content(arrowX: icon.midX - x)
        host.frame = NSRect(origin: .zero, size: size)

        let panel = CalloutPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                                 backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.isReleasedWhenClosed = false
        // Light or dark as the theme chosen in Settings, like the menu.
        switch appState.appTheme {
        case .light: panel.appearance = NSAppearance(named: .aqua)
        case .dark: panel.appearance = NSAppearance(named: .darkAqua)
        case .system: panel.appearance = nil
        }
        panel.contentView = host
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.invalidateShadow()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.2; panel.animator().alphaValue = 1 }
        self.panel = panel
        UserDefaults.standard.set(version, forKey: Self.shownKey)

        // Opening the menu answers it: the menu's window becomes key when it opens.
        menuObserver = NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] note in
                guard let window = note.object as? NSWindow,
                      window.className.contains("MenuBarExtraWindow") else { return }
                self?.close()
            }
    }

    private func close() {
        menuObserver = nil
        guard let panel else { return }
        self.panel = nil
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.15; panel.animator().alphaValue = 0 },
                                             completionHandler: { panel.orderOut(nil) })
    }

    /// The app's menu bar icon. SwiftUI's MenuBarExtra does not hand out its NSStatusItem,
    /// so this finds the button in the status bar window AppKit made for it.
    private static func statusItemButton() -> NSView? {
        // `start` runs in the App's init, before NSApplication exists.
        guard let app = NSApp as NSApplication? else { return nil }
        for window in app.windows where window.className.contains("NSStatusBarWindow") && window.isVisible {
            if let button = find(NSStatusBarButton.self, in: window.contentView) { return button }
        }
        return nil
    }

    private static func find<T: NSView>(_ type: T.Type, in view: NSView?) -> T? {
        guard let view else { return nil }
        if let match = view as? T { return match }
        for subview in view.subviews {
            if let match = find(type, in: subview) { return match }
        }
        return nil
    }
}

/// Takes clicks on its buttons without activating the app.
private final class CalloutPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// A rounded rectangle with an arrow on top whose tip is at `arrowX`: the callout's outline.
/// The content sits `CalloutBubble.arrowHeight` below the top.
struct CalloutBubble: Shape {
    static let arrowHeight: CGFloat = 11
    static let arrowWidth: CGFloat = 32
    var arrowX: CGFloat
    var cornerRadius: CGFloat = 16

    func path(in rect: CGRect) -> Path {
        let body = CGRect(x: rect.minX, y: rect.minY + Self.arrowHeight,
                          width: rect.width, height: rect.height - Self.arrowHeight)
        let half = Self.arrowWidth / 2
        let tip = min(max(arrowX, body.minX + cornerRadius + half), body.maxX - cornerRadius - half)
        let r = min(cornerRadius, body.width / 2, body.height / 2)
        // One outline, so a stroke runs around the arrow and not across its base.
        var path = Path()
        path.move(to: CGPoint(x: body.minX + r, y: body.minY))
        // The arrow as macOS draws a popover's: its base flares into the edge, its sides
        // run straight, and its tip is rounded.
        let base = body.minY, top = rect.minY
        let flare: CGFloat = 7, tipRound: CGFloat = 2.6
        path.addLine(to: CGPoint(x: tip - half, y: base))
        path.addQuadCurve(to: CGPoint(x: tip - half + flare, y: base - 3.2),
                          control: CGPoint(x: tip - half + flare * 0.55, y: base))
        path.addLine(to: CGPoint(x: tip - tipRound, y: top + 1.3))
        path.addQuadCurve(to: CGPoint(x: tip + tipRound, y: top + 1.3),
                          control: CGPoint(x: tip, y: top - 0.4))
        path.addLine(to: CGPoint(x: tip + half - flare, y: base - 3.2))
        path.addQuadCurve(to: CGPoint(x: tip + half, y: base),
                          control: CGPoint(x: tip + half - flare * 0.55, y: base))
        path.addArc(tangent1End: CGPoint(x: body.maxX, y: body.minY),
                    tangent2End: CGPoint(x: body.maxX, y: body.maxY), radius: r)
        path.addArc(tangent1End: CGPoint(x: body.maxX, y: body.maxY),
                    tangent2End: CGPoint(x: body.minX, y: body.maxY), radius: r)
        path.addArc(tangent1End: CGPoint(x: body.minX, y: body.maxY),
                    tangent2End: CGPoint(x: body.minX, y: body.minY), radius: r)
        path.addArc(tangent1End: CGPoint(x: body.minX, y: body.minY),
                    tangent2End: CGPoint(x: body.maxX, y: body.minY), radius: r)
        path.closeSubpath()
        return path
    }
}
