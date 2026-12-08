import Foundation

/// Eén foto die de gebruiker heeft weggetikt en die in de retentieperiode zit.
struct TrashItem: Codable, Identifiable {
    let id: String // PhotoAsset.id
    let markedDate: Date
    var reason: String // bijv. "Dubbel" of "Op deze dag"
    /// File size when it was discarded; nil when unknown or written by a version before
    /// specs/free-up-space.md (AC 3, 4).
    var byteSize: Int64?
}

/// Eigen prullenbak met retentie: foto's blijven eerst in de bibliotheek maar
/// verdwijnen uit de opschoon-weergaven. Pas na de retentieperiode (of handmatig
/// "legen") worden ze echt uit de bron verwijderd.
///
/// De lijst wordt bewaard in Documents/trash.json en overleeft dus herstarts.
@MainActor
final class TrashStore: ObservableObject {
    @Published private(set) var items: [TrashItem] = []
    /// Levensduur-teller: totaal aantal opgeschoonde items (weggegooid min
    /// teruggezet). Blijft staan ook nadat items definitief zijn verwijderd.
    @Published private(set) var totalCleaned: Int
    /// Lifetime size of cleaned items in bytes (discarded minus restored); survives purging
    /// (specs/free-up-space.md AC 6).
    @Published private(set) var totalCleanedBytes: Int64
    /// Looks up a size the asset does not carry itself (PhotoKit sizes come from `SizeStore`).
    var sizeLookup: (@MainActor (PhotoAsset) -> Int64)?

    let retentionDays = 30

    private let fileURL: URL
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let now: () -> Date
    private let totalCleanedKey = "totalCleaned"
    private let totalCleanedBytesKey = "totalCleanedBytes"

    /// The app's own list in Documents/trash.json.
    nonisolated static var standardFileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("trash.json")
    }

    /// Tests pass their own file, defaults, calendar and clock; the app uses the defaults.
    init(
        fileURL: URL = TrashStore.standardFileURL,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current,
        now: @escaping () -> Date = { Date() }
    ) {
        self.fileURL = fileURL
        self.defaults = defaults
        self.calendar = calendar
        self.now = now
        totalCleaned = defaults.integer(forKey: totalCleanedKey)
        totalCleanedBytes = Int64(defaults.integer(forKey: totalCleanedBytesKey))
        load()
    }

    // MARK: - Query

    func contains(_ id: String) -> Bool {
        items.contains { $0.id == id }
    }

    /// Alle ids in de prullenbak — handig om ze uit andere weergaven te filteren.
    var trashedIDs: Set<String> {
        Set(items.map(\.id))
    }

    func expiryDate(for item: TrashItem) -> Date {
        calendar.date(byAdding: .day, value: retentionDays, to: item.markedDate) ?? item.markedDate
    }

    /// Hele dagen tot definitieve verwijdering (0 = vandaag verlopen).
    func daysLeft(for item: TrashItem) -> Int {
        let days = calendar.dateComponents([.day], from: now(), to: expiryDate(for: item)).day ?? 0
        return max(0, days)
    }

    var expiredItems: [TrashItem] {
        items.filter { expiryDate(for: $0) <= now() }
    }

    // MARK: - Muteren

    func mark(_ asset: PhotoAsset, reason: String) {
        guard !contains(asset.id) else { return }
        let size = asset.byteSize > 0 ? asset.byteSize : (sizeLookup?(asset) ?? 0)
        items.append(TrashItem(id: asset.id, markedDate: now(), reason: reason, byteSize: size > 0 ? size : nil))
        totalCleaned += 1
        totalCleanedBytes += max(0, size)
        saveCounters()
        save()
    }

    func restore(_ id: String) {
        guard let item = items.first(where: { $0.id == id }) else { return }
        items.removeAll { $0.id == id }
        totalCleaned = max(0, totalCleaned - 1)
        totalCleanedBytes = max(0, totalCleanedBytes - (item.byteSize ?? 0))
        saveCounters()
        save()
    }

    /// Verwijdert deze ids uit de prullenbak-administratie (aan te roepen nadat ze
    /// echt uit de bron zijn verwijderd).
    func forget(_ ids: [String]) {
        let set = Set(ids)
        items.removeAll { set.contains($0.id) }
        save()
    }

    /// Total recorded size of the items in the trash (AC 5).
    var itemsBytes: Int64 {
        items.reduce(0) { $0 + ($1.byteSize ?? 0) }
    }

    // MARK: - Persistentie

    private func saveCounters() {
        defaults.set(totalCleaned, forKey: totalCleanedKey)
        defaults.set(Int(totalCleanedBytes), forKey: totalCleanedBytesKey)
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        items = (try? JSONDecoder().decode([TrashItem].self, from: data)) ?? []
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
