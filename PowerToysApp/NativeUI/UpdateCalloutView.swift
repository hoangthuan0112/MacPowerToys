import SwiftUI

/// What the popover at the menu bar icon says when an update is downloaded (UpdateCallout).
/// This edition has no Sparkle, so it is never shown; it keeps both editions building.
struct UpdateCalloutView: View {
    @ObservedObject var appState: AppState
    let version: String
    /// Where the bubble's arrow points, from the leading edge.
    let arrowX: CGFloat
    let onRestart: () -> Void
    let onLater: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("update.callout.title")).font(.headline)
                    Text(L("update.callout.message", version))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } icon: {
                Image(systemName: "arrow.down.circle")
            }
            HStack {
                Spacer()
                Button(L("update.callout.later"), action: onLater)
                Button(L("menubar.update.restart"), action: onRestart)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(14)
        .frame(width: 320)
        .padding(.top, CalloutBubble.arrowHeight)
        .background(CalloutBubble(arrowX: arrowX).fill(Color(nsColor: .windowBackgroundColor)))
        .overlay(CalloutBubble(arrowX: arrowX).stroke(Color(nsColor: .separatorColor), lineWidth: 0.5))
        .environment(\.locale, appState.effectiveLocale)
    }
}
