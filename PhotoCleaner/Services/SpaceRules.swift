import Foundation

/// Order within a deck or grid (specs/free-up-space.md); not used for random browsing.
enum MediaSort: String, CaseIterable, Identifiable {
    case newest, oldest, largest
    var id: String {
        rawValue
    }

    var label: String {
        switch self {
        case .newest: return "Nieuwste eerst"
        case .oldest: return "Oudste eerst"
        case .largest: return "Grootste eerst"
        }
    }

    var systemImage: String {
        switch self {
        case .newest: return "arrow.down"
        case .oldest: return "arrow.up"
        case .largest: return "externaldrive"
        }
    }
}

/// One entry of the folder (NAS) or album (iPhone) filter, with what it still holds.
struct FolderSummary: Equatable, Identifiable {
    /// NAS: the folder name; iPhone: the album's local identifier.
    let id: String
    let name: String
    let count: Int
    let bytes: Int64
}

/// Pure rules behind "Ruimte vrijmaken", the same as the Android `MediaSelection` additions.
enum SpaceRules {
    /// The undecided-item threshold from which the "largest files" card shows (AC 16).
    static let spaceCardMinBytes: Int64 = 1_000_000_000

    /// `items` in `order`. Newest/oldest go by date (undated last); largest goes by size, ties
    /// newest first, unknown sizes (0) last (AC 7). `size` looks up a size that the asset
    /// itself does not carry (PhotoKit sizes are fetched lazily).
    static func sorted(
        _ items: [PhotoAsset],
        by order: MediaSort,
        size: (PhotoAsset) -> Int64 = { $0.byteSize }
    ) -> [PhotoAsset] {
        switch order {
        case .newest:
            return items.sorted { a, b in
                switch (a.creationDate, b.creationDate) {
                case let (da?, db?): return da > db
                case (.some, nil): return true
                default: return false
                }
            }
        case .oldest:
            return items.sorted { a, b in
                switch (a.creationDate, b.creationDate) {
                case let (da?, db?): return da < db
                case (.some, nil): return true
                default: return false
                }
            }
        case .largest:
            let sizes = Dictionary(items.map { ($0.id, size($0)) }, uniquingKeysWith: { first, _ in first })
            return items.sorted { a, b in
                let sa = sizes[a.id] ?? 0
                let sb = sizes[b.id] ?? 0
                if sa != sb { return sa > sb }
                return (a.creationDate ?? .distantPast) > (b.creationDate ?? .distantPast)
            }
        }
    }

    /// The NAS folders in `items` that still hold undecided items, largest total first (ties by
    /// name). Items without a folder are left out (AC 10, 13).
    static func folders(
        _ items: [PhotoAsset],
        decided: Set<String>,
        size: (PhotoAsset) -> Int64 = { $0.byteSize }
    ) -> [FolderSummary] {
        var groups: [String: (count: Int, bytes: Int64)] = [:]
        for asset in items where !decided.contains(asset.id) {
            guard let folder = asset.folder else { continue }
            let current = groups[folder] ?? (0, 0)
            groups[folder] = (current.count + 1, current.bytes + size(asset))
        }
        return groups
            .map { FolderSummary(id: $0.key, name: $0.key, count: $0.value.count, bytes: $0.value.bytes) }
            .sorted { $0.bytes != $1.bytes ? $0.bytes > $1.bytes : $0.name < $1.name }
    }

    /// Albums (id, title, member ids) as filter entries: undecided members of `items` only,
    /// empty albums left out, largest count first (AC 14; sizes may not be known yet).
    static func albums(
        _ albums: [(id: String, title: String, members: Set<String>)],
        items: [PhotoAsset],
        decided: Set<String>,
        size: (PhotoAsset) -> Int64 = { $0.byteSize }
    ) -> [FolderSummary] {
        let byID = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return albums
            .map { album in
                var count = 0
                var bytes: Int64 = 0
                for id in album.members where !decided.contains(id) {
                    guard let asset = byID[id] else { continue }
                    count += 1
                    bytes += size(asset)
                }
                return FolderSummary(id: album.id, name: album.title, count: count, bytes: bytes)
            }
            .filter { $0.count > 0 }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.name < $1.name }
    }

    /// Total size of `items` that are not in `decided`; unknown sizes count as 0.
    static func undecidedBytes(
        _ items: [PhotoAsset],
        decided: Set<String>,
        size: (PhotoAsset) -> Int64 = { $0.byteSize }
    ) -> Int64 {
        items.reduce(0) { decided.contains($1.id) ? $0 : $0 + size($1) }
    }

    /// A file size in the system's short format ("4,2 MB"), or nil when unknown, so the UI
    /// never shows "0 MB".
    static func sizeText(_ bytes: Int64) -> String? {
        guard bytes > 0 else { return nil }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
