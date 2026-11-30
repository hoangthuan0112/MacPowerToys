import Foundation
import PowerToysCore

func L(_ key: String) -> String {
    L10n.string(key, bundle: .main)
}

func L(_ key: String, _ args: CVarArg...) -> String {
    let template = L10n.string(key, bundle: .main)
    let locale = Locale(identifier: L10n.resolvedLanguageCode())
    return String(format: template, locale: locale, arguments: args)
}
