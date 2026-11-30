import Foundation

public enum CommunitySync {
    public static let baseURL = "https://raw.githubusercontent.com/hoangthuan0112/MacPowerToys/main/community"

    public static var excludedAppsURL: URL {
        URL(string: "\(baseURL)/excluded-apps.json")!
    }

    public static var gameAppsURL: URL {
        URL(string: "\(baseURL)/game-apps.json")!
    }

    public static var macroPresetsURL: URL {
        URL(string: "\(baseURL)/macros-presets.json")!
    }

    public static var knownKeyboardsURL: URL {
        URL(string: "\(baseURL)/known-keyboards.json")!
    }

    /// Merges incoming apps into `existing` without duplicating existing IDs
    /// and without re-adding IDs the user explicitly dismissed.
    public static func mergeApps(
        existing: [ExcludedApp],
        incoming: [ExcludedApp],
        dismissedIDs: Set<String>
    ) -> (merged: [ExcludedApp], addedCount: Int) {
        var result = existing
        var seen = Set(existing.map(\.id))
        var added = 0

        for item in incoming {
            let trimmedID = item.id.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedID.isEmpty,
                  !seen.contains(trimmedID),
                  !dismissedIDs.contains(trimmedID) else { continue }
            let trimmedName = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            result.append(ExcludedApp(id: trimmedID, name: trimmedName.isEmpty ? trimmedID : trimmedName))
            seen.insert(trimmedID)
            added += 1
        }
        return (result, added)
    }

    /// Merges incoming macros into `existing`, skipping duplicate triggers.
    public static func mergeMacros(
        existing: [MacroEntry],
        incoming: [MacroEntry]
    ) -> (merged: [MacroEntry], addedCount: Int) {
        var result = existing
        var seenTriggers = Set(existing.map(\.trigger))
        var added = 0

        for item in incoming {
            let trigger = item.trigger.trimmingCharacters(in: .whitespacesAndNewlines)
            let replacement = item.replacement.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trigger.isEmpty, !replacement.isEmpty, !seenTriggers.contains(trigger) else { continue }
            result.append(MacroEntry(trigger: trigger, replacement: replacement))
            seenTriggers.insert(trigger)
            added += 1
        }
        return (result, added)
    }

    public static func decodeApps(from data: Data) throws -> [ExcludedApp] {
        try JSONDecoder().decode([ExcludedApp].self, from: data)
    }

    public static func decodeMacros(from data: Data) throws -> [MacroEntry] {
        try JSONDecoder().decode([MacroEntry].self, from: data)
    }

    public static func decodeKnownKeyboards(from data: Data) throws -> [ExcludedApp] {
        try JSONDecoder().decode([ExcludedApp].self, from: data)
    }

    /// Merges incoming `VID:PID` → keyboard name entries into the synced catalog.
    /// Existing keys are updated when the remote name changes so catalog corrections propagate.
    public static func mergeKnownKeyboards(
        existing: [String: String],
        incoming: [ExcludedApp]
    ) -> (merged: [String: String], updatedCount: Int) {
        var result = existing
        var updated = 0

        for item in incoming {
            let key = item.id.trimmingCharacters(in: .whitespacesAndNewlines)
            let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty, !name.isEmpty else { continue }
            if result[key] != name {
                result[key] = name
                updated += 1
            }
        }
        return (result, updated)
    }

    public static func encodePrettyJSON<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(value)
    }
}
