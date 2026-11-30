import Foundation

/// A list that can be filled from the community catalog on GitHub.
public enum CommunityList: String, CaseIterable, Sendable {
    case excludedApps
    case gameApps
    case macros
    case keyboards
}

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
    ) -> (merged: [ExcludedApp], addedCount: Int, addedIDs: [String]) {
        var result = existing
        var seen = Set(existing.map(\.id))
        var addedIDs: [String] = []

        for item in incoming {
            let trimmedID = item.id.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedID.isEmpty,
                  !seen.contains(trimmedID),
                  !dismissedIDs.contains(trimmedID) else { continue }
            let trimmedName = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            result.append(ExcludedApp(id: trimmedID, name: trimmedName.isEmpty ? trimmedID : trimmedName))
            seen.insert(trimmedID)
            addedIDs.append(trimmedID)
        }
        return (result, addedIDs.count, addedIDs)
    }

    /// Merges incoming macros into `existing`, skipping duplicate and dismissed triggers.
    public static func mergeMacros(
        existing: [MacroEntry],
        incoming: [MacroEntry],
        dismissedTriggers: Set<String> = []
    ) -> (merged: [MacroEntry], addedCount: Int, addedTriggers: [String]) {
        var result = existing
        var seenTriggers = Set(existing.map(\.trigger))
        var addedTriggers: [String] = []

        for item in incoming {
            let trigger = item.trigger.trimmingCharacters(in: .whitespacesAndNewlines)
            let replacement = item.replacement.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trigger.isEmpty, !replacement.isEmpty,
                  !seenTriggers.contains(trigger), !dismissedTriggers.contains(trigger) else { continue }
            result.append(MacroEntry(trigger: trigger, replacement: replacement))
            seenTriggers.insert(trigger)
            addedTriggers.append(trigger)
        }
        return (result, addedTriggers.count, addedTriggers)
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
    ///
    /// The synced catalog only keeps names that differ from `builtIn` (the catalog bundled with the app),
    /// so a remote list identical to the bundled one adds nothing. Existing keys are updated when the
    /// remote name changes so catalog corrections propagate; dismissed keys are skipped.
    public static func mergeKnownKeyboards(
        existing: [String: String],
        incoming: [ExcludedApp],
        builtIn: [String: String] = [:],
        dismissedIDs: Set<String> = []
    ) -> (merged: [String: String], addedCount: Int, updatedCount: Int, addedIDs: [String]) {
        var result = existing
        var addedIDs: [String] = []
        var updated = 0

        for item in incoming {
            let key = item.id.trimmingCharacters(in: .whitespacesAndNewlines)
            let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty, !name.isEmpty, !dismissedIDs.contains(key) else { continue }

            if builtIn[key] == name {
                // Remote agrees with the bundled name: a synced override is no longer needed.
                if result.removeValue(forKey: key) != nil { updated += 1 }
                continue
            }
            switch result[key] {
            case nil:
                result[key] = name
                addedIDs.append(key)
            case let current? where current != name:
                result[key] = name
                updated += 1
            default:
                break
            }
        }
        return (result, addedIDs.count, updated, addedIDs)
    }

    /// Drops synced entries that just repeat the bundled catalog (left over from older versions).
    public static func pruneKnownKeyboards(
        _ synced: [String: String],
        builtIn: [String: String]
    ) -> [String: String] {
        synced.filter { builtIn[$0.key] != $0.value }
    }

    public static func encodePrettyJSON<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(value)
    }
}
