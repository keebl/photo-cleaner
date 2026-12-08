import Foundation

/// File sizes for PhotoKit assets, which do not carry one (specs/free-up-space.md,
/// Performance). Sizes are fetched lazily in the background through `PhotoSource.byteSizes`,
/// in small batches, and cached on disk per id + modification date, so a second start only
/// sizes new or edited items. NAS assets already know their size and are not looked up.
@MainActor
final class SizeStore: ObservableObject {
    /// Bumped after every batch, so views that sort or sum by size refresh.
    @Published private(set) var revision = 0
    /// True while sizes are still being fetched.
    @Published private(set) var isFilling = false
    /// How many sizes are still to be fetched.
    @Published private(set) var pending = 0

    private struct Entry: Codable {
        /// `modificationDate` as seconds since 1970; a different value means a stale size.
        let m: Double?
        /// Size in bytes.
        let s: Int64
    }

    private var entries: [String: Entry] = [:]
    private let fileURL: URL
    private var fillTask: Task<Void, Never>?

    init(fileURL: URL? = nil) {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        self.fileURL = fileURL ?? caches.appendingPathComponent("sizes.json")
        if let data = try? Data(contentsOf: self.fileURL),
           let decoded = try? JSONDecoder().decode([String: Entry].self, from: data)
        {
            entries = decoded
        }
    }

    /// The asset's own size when it has one (NAS), else the cached size, else 0 (unknown).
    func size(of asset: PhotoAsset) -> Int64 {
        if asset.byteSize > 0 { return asset.byteSize }
        guard let entry = entries[asset.id], entry.m == asset.modificationDate?.timeIntervalSince1970 else { return 0 }
        return entry.s
    }

    /// Stores known sizes (also used by tests).
    func record(_ sizes: [String: Int64], for assets: [PhotoAsset]) {
        for asset in assets {
            guard let size = sizes[asset.id] else { continue }
            entries[asset.id] = Entry(m: asset.modificationDate?.timeIntervalSince1970, s: size)
        }
        revision += 1
    }

    /// Fetches the missing sizes of `assets` from `source` in the background. A new call
    /// replaces a running one (e.g. after a library change).
    func fill(_ assets: [PhotoAsset], from source: PhotoSource) {
        fillTask?.cancel()
        let missing = assets.filter { size(of: $0) == 0 && $0.byteSize == 0 }
        guard !missing.isEmpty else {
            isFilling = false
            pending = 0
            return
        }
        isFilling = true
        pending = missing.count
        fillTask = Task { [weak self] in
            for start in stride(from: 0, to: missing.count, by: Self.batchSize) {
                if Task.isCancelled {
                    self?.save() // keep what a replaced run already fetched
                    return
                }
                let batch = Array(missing[start ..< min(start + Self.batchSize, missing.count)])
                let sizes = await source.byteSizes(for: batch)
                guard let self else { return }
                self.record(sizes, for: batch)
                self.pending = max(0, missing.count - start - batch.count)
            }
            guard let self else { return }
            self.isFilling = false
            self.pending = 0
            self.save()
        }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    private static let batchSize = 300
}
