import Foundation

/// The cached entitlement, so Pro works offline and at start-up before StoreKit answers
/// (specs/pro-unlock.md AC 16). Stored as JSON in Application Support, written atomically
/// and excluded from backup: a restore on a new device asks the store again.
struct EntitlementStore {
    private struct Payload: Codable {
        var state: ProState
    }

    let fileURL: URL

    /// The app's own cache file.
    static func standard() -> EntitlementStore {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return EntitlementStore(fileURL: base.appendingPathComponent("pro-entitlement.json"))
    }

    /// The cached state; FREE when there is no cache or it cannot be read.
    func load() -> ProState {
        guard let data = try? Data(contentsOf: fileURL),
              let payload = try? JSONDecoder().decode(Payload.self, from: data)
        else { return .free }
        return payload.state
    }

    func save(_ state: ProState) {
        guard let data = try? JSONEncoder().encode(Payload(state: state)) else { return }
        let directory = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard (try? data.write(to: fileURL, options: .atomic)) != nil else { return }
        var url = fileURL
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
    }
}
