import AppIntents
import PowerToysCore
import SwiftUI
import WidgetKit

struct ToggleVietnameseIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Bật/Tắt Tiếng Việt"

    @Parameter(title: "Đang bật")
    var value: Bool

    func perform() async throws -> some IntentResult {
        SharedSettingsStore.shared.isVietnameseEnabled = value
        return .result()
    }
}

struct SwitchInputMethodIntent: AppIntent {
    static let title: LocalizedStringResource = "Chuyển kiểu gõ Telex / VNI"

    func perform() async throws -> some IntentResult {
        let store = SharedSettingsStore.shared
        store.inputMethod = (store.inputMethod == .telex) ? .vni : .telex
        return .result()
    }
}

struct ToggleReverseMouseScrollIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Đảo cuộn chuột ngoài"

    @Parameter(title: "Đang bật")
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
                "Bộ gõ Việt",
                isOn: SharedSettingsStore.shared.isVietnameseEnabled,
                action: ToggleVietnameseIntent()
            ) { isEnabled in
                Label(
                    isEnabled ? "Tiếng Việt" : "Tiếng Anh",
                    systemImage: isEnabled ? "character.textbox" : "keyboard"
                )
            }
        }
        .displayName("Bật/Tắt Tiếng Việt")
        .description("Bật hoặc tắt nhanh bộ gõ Tiếng Việt từ Control Center.")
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
        .displayName("Kiểu gõ (Telex / VNI)")
        .description("Chuyển nhanh giữa kiểu gõ Telex và VNI.")
    }
}

struct ReverseMouseScrollControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.macpowertoys.control.reverseScroll") {
            ControlWidgetToggle(
                "Cuộn chuột ngoài",
                isOn: SharedSettingsStore.shared.reverseMouseScroll,
                action: ToggleReverseMouseScrollIntent()
            ) { isReversed in
                Label(
                    isReversed ? "Đảo cuộn: Bật" : "Đảo cuộn: Tắt",
                    systemImage: "computermouse"
                )
            }
        }
        .displayName("Đảo cuộn chuột ngoài")
        .description("Đảo chiều cuộn cho chuột ngoài mà vẫn giữ nguyên Trackpad.")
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
