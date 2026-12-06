import SwiftUI

/// The pages of the Settings window, shared by both editions.
enum SettingsSection: String, CaseIterable, Identifiable {
    case general
    case keyboard
    case mouse
    case externalKeyboard
    case macros
    case excludedApps
    case gameMode
    case keepAwake

    var id: String { rawValue }

    /// The pages this edition shows, in order.
    static var visibleCases: [SettingsSection] {
        allCases.filter { $0 != .externalKeyboard || AppEdition.supportsKeyboardRemap }
    }

    var title: String {
        switch self {
        case .general: return L("settings.section.general")
        case .keyboard: return L("settings.section.keyboard")
        case .mouse: return L("settings.section.mouse")
        case .externalKeyboard: return L("settings.section.externalKeyboard")
        case .macros: return L("settings.section.macros")
        case .excludedApps: return L("settings.section.excludedApps")
        case .gameMode: return L("settings.section.gameMode")
        case .keepAwake: return L("settings.section.keepAwake")
        }
    }

    var systemImage: String {
        switch self {
        case .general: return "gearshape.fill"
        case .keyboard: return "keyboard"
        case .mouse: return "computermouse.fill"
        case .externalKeyboard: return "command.square.fill"
        case .macros: return "text.badge.plus"
        case .excludedApps: return "app.badge.checkmark"
        case .gameMode: return "gamecontroller.fill"
        case .keepAwake: return "cup.and.heat.waves.fill"
        }
    }

    var badgeColor: Color {
        switch self {
        case .general: return .gray
        case .keyboard: return .blue
        case .mouse: return .orange
        case .externalKeyboard: return .teal
        case .macros: return .purple
        case .excludedApps: return .green
        case .gameMode: return .pink
        case .keepAwake: return .brown
        }
    }
}
