import Foundation

public enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case system
    case english = "en"
    case vietnamese = "vi"

    public var displayName: String {
        switch self {
        case .system: return L10n.core("language.system")
        case .english: return "English"
        case .vietnamese: return "Tiếng Việt"
        }
    }
}

/// Light or dark appearance of the app's own windows and popover.
public enum AppTheme: String, Codable, CaseIterable, Sendable {
    case system
    case light
    case dark

    public var displayName: String {
        switch self {
        case .system: return L10n.core("theme.system")
        case .light: return L10n.core("theme.light")
        case .dark: return L10n.core("theme.dark")
        }
    }
}

public enum L10n {
    public static func resolvedLanguageCode(
        for language: AppLanguage = SharedSettingsStore.shared.appLanguage,
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> String {
        switch language {
        case .english:
            return "en"
        case .vietnamese:
            return "vi"
        case .system:
            if let preferred = preferredLanguages.first?.lowercased(),
               preferred == "vi" || preferred.hasPrefix("vi-") || preferred.hasPrefix("vi_") {
                return "vi"
            }
            return "en"
        }
    }

    public static func string(
        _ key: String,
        bundle: Bundle,
        language: AppLanguage = SharedSettingsStore.shared.appLanguage,
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> String {
        let code = resolvedLanguageCode(for: language, preferredLanguages: preferredLanguages)
        if let path = bundle.path(forResource: code, ofType: "lproj"),
           let localizedBundle = Bundle(path: path) {
            return localizedBundle.localizedString(forKey: key, value: nil, table: nil)
        }
        return bundle.localizedString(forKey: key, value: nil, table: nil)
    }

    public static func format(
        _ key: String,
        bundle: Bundle,
        language: AppLanguage = SharedSettingsStore.shared.appLanguage,
        _ args: CVarArg...
    ) -> String {
        let template = string(key, bundle: bundle, language: language)
        let locale = Locale(identifier: resolvedLanguageCode(for: language))
        return String(format: template, locale: locale, arguments: args)
    }

    public static func core(_ key: String) -> String {
        string(key, bundle: .module)
    }
}
