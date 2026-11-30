import AppIntents
import PowerToysCore
import SwiftUI
import WidgetKit

struct ToggleVietnameseIntent: SetValueIntent {
    static let title: LocalizedStringResource = "intent.toggleVietnamese.title"

    @Parameter(title: "intent.param.enabled")
    var value: Bool

    func perform() async throws -> some IntentResult {
        SharedSettingsStore.shared.isVietnameseEnabled = value
        return .result()
    }
}

struct SwitchInputMethodIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.switchInputMethod.title"

    func perform() async throws -> some IntentResult {
        let store = SharedSettingsStore.shared
        store.inputMethod = (store.inputMethod == .telex) ? .vni : .telex
        return .result()
    }
}

struct ToggleReverseMouseScrollIntent: SetValueIntent {
    static let title: LocalizedStringResource = "intent.toggleReverseScroll.title"

    @Parameter(title: "intent.param.enabled")
    var value: Bool

    func perform() async throws -> some IntentResult {
        SharedSettingsStore.shared.reverseMouseScroll = value
        return .result()
    }
}

struct VietnameseToggleControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.macpowertoys.control.vietnamese") {
            ControlWidgetToggle(
                L10n.string("control.vietnamese.title", bundle: .main),
                isOn: SharedSettingsStore.shared.isVietnameseEnabled,
                action: ToggleVietnameseIntent()
            ) { isEnabled in
                Label(
                    L10n.string(isEnabled ? "control.vietnamese.on" : "control.vietnamese.off", bundle: .main),
                    systemImage: isEnabled ? "character.textbox" : "keyboard"
                )
            }
        }
        .displayName("control.vietnamese.displayName")
        .description("control.vietnamese.description")
    }
}

struct InputMethodControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.macpowertoys.control.inputMethod") {
            ControlWidgetButton(action: SwitchInputMethodIntent()) {
                let method = SharedSettingsStore.shared.inputMethod
                Label(method.displayName, systemImage: "keyboard.badge.ellipsis")
            }
        }
        .displayName("control.inputMethod.displayName")
        .description("control.inputMethod.description")
    }
}

struct ReverseMouseScrollControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.macpowertoys.control.reverseScroll") {
            ControlWidgetToggle(
                L10n.string("control.reverseScroll.title", bundle: .main),
                isOn: SharedSettingsStore.shared.reverseMouseScroll,
                action: ToggleReverseMouseScrollIntent()
            ) { isReversed in
                Label(
                    L10n.string(isReversed ? "control.reverseScroll.on" : "control.reverseScroll.off", bundle: .main),
                    systemImage: "computermouse"
                )
            }
        }
        .displayName("control.reverseScroll.displayName")
        .description("control.reverseScroll.description")
    }
}

@main
struct PowerToysControlBundle: WidgetBundle {
    var body: some Widget {
        VietnameseToggleControl()
        InputMethodControl()
        ReverseMouseScrollControl()
    }
}
