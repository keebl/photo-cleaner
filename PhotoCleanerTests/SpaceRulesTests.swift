import Foundation
@testable import PhotoCleaner
import Testing

/// "Ruimte vrijmaken" rules (specs/free-up-space.md): size sort, folder and album filter
/// entries, space counters in the trash and the size cache.
private func item(
    _ id: String,
    _ day: String?,
    bytes: Int64 = 1,
    kind: MediaKind = .photo,
    folder: String? = nil,
    modified: Date? = nil
) -> PhotoAsset {
    let date = day.flatMap { ISO8601DateFormatter().date(from: "\($0)T12:00:00Z") }
    var asset = PhotoAsset(
        id: id,
        creationDate: date,
        modificationDate: modified,
        pixelWidth: 10,
        pixelHeight: 10,
        byteSize: bytes,
        filename: nil
    )
    asset.kind = kind
    asset.folder = folder
    return asset
}

private let sized = [
    item("small", "2024-05-01", bytes: 100, folder: "Camera"),
    item("big", "2020-01-01", bytes: 9000, folder: "WhatsApp"),
    item("mid1", "2021-01-01", bytes: 500, folder: "WhatsApp"),
    item("mid2", "2023-01-01", bytes: 500, folder: "Camera"),
    item("unknown", "2025-01-01", bytes: 0, folder: "Download"),
    item("undated", nil, bytes: 50, folder: "Camera"),
]

struct SpaceRulesTests {
    @Test func newestFirstPutsUndatedLast() {
        #expect(SpaceRules.sorted(sized, by: .newest).map(\.id) == ["unknown", "small", "mid2", "mid1", "big", "undated"])
    }

    @Test func oldestFirstPutsUndatedLast() {
        #expect(SpaceRules.sorted(sized, by: .oldest).map(\.id) == ["big", "mid1", "mid2", "small", "unknown", "undated"])
    }

    @Test func largestFirstBreaksTiesOnNewestAndPutsUnknownLast() {
        #expect(SpaceRules.sorted(sized, by: .largest).map(\.id) == ["big", "mid2", "mid1", "small", "undated", "unknown"])
    }

    @Test func largestFirstUsesTheSizeLookup() {
        let lazy = [item("a", "2024-01-01", bytes: 0), item("b", "2024-01-02", bytes: 0)]
        let sizes: [String: Int64] = ["a": 700, "b": 10]
        #expect(SpaceRules.sorted(lazy, by: .largest, size: { sizes[$0.id] ?? 0 }).map(\.id) == ["a", "b"])
    }

    @Test func foldersAreLargestFirstWithoutDecidedItems() {
        #expect(SpaceRules.folders(sized, decided: []) == [
            FolderSummary(id: "WhatsApp", name: "WhatsApp", count: 2, bytes: 9500),
            FolderSummary(id: "Camera", name: "Camera", count: 3, bytes: 650),
            FolderSummary(id: "Download", name: "Download", count: 1, bytes: 0),
        ])
        #expect(SpaceRules.folders(sized, decided: ["big"]).map(\.id) == ["Camera", "WhatsApp", "Download"])
    }

    @Test func itemsWithoutAFolderAreNotListed() {
        #expect(SpaceRules.folders([item("x", "2024-01-01")], decided: []).isEmpty)
    }

    @Test func albumsCountUndecidedMembersAndSkipEmptyOnes() {
        let albums: [(id: String, title: String, members: Set<String>)] = [
            ("a1", "WhatsApp", ["big", "mid1", "gone"]),
            ("a2", "Vakantie", ["small"]),
            ("a3", "Leeg", ["gone"]),
        ]
        let entries = SpaceRules.albums(albums, items: sized, decided: ["mid1"])
        // Same count: ordered by name.
        #expect(entries == [
            FolderSummary(id: "a2", name: "Vakantie", count: 1, bytes: 100),
            FolderSummary(id: "a1", name: "WhatsApp", count: 1, bytes: 9000),
        ])
    }

    @Test func undecidedBytesSumsOnlyWhatIsLeft() {
        #expect(SpaceRules.undecidedBytes(sized, decided: []) == 10150)
        #expect(SpaceRules.undecidedBytes(sized, decided: ["big"]) == 1150)
    }

    @Test func unknownSizeHasNoText() {
        #expect(SpaceRules.sizeText(0) == nil)
        #expect(SpaceRules.sizeText(-5) == nil)
        #expect(SpaceRules.sizeText(4_200_000) != nil)
    }

    @Test func freeUsersCannotOpenAll() {
        #expect(!ProGate.allowsBrowse(.free, .all))
        #expect(ProGate.allowsBrowse(.pro, .all))
        #expect(ProGate.effectiveBrowse(.free, .all) == .day)
    }
}

@MainActor
struct TrashSizeTests {
    private func makeStore() -> (TrashStore, URL, UserDefaults) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("trash-\(UUID().uuidString).json")
        let suite = "trash-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        return (TrashStore(fileURL: url, defaults: defaults), url, defaults)
    }

    @Test func sizeIsStoredOnMarkAndSubtractedOnRestore() {
        let (store, _, _) = makeStore()
        store.mark(item("a", "2024-01-01", bytes: 3000), reason: "Op deze dag")
        store.mark(item("b", "2024-01-01", bytes: 500), reason: "Op deze dag")
        #expect(store.items.map(\.byteSize) == [3000, 500])
        #expect(store.totalCleanedBytes == 3500)
        #expect(store.itemsBytes == 3500)

        store.restore("a")
        #expect(store.totalCleanedBytes == 500)
        #expect(store.totalCleaned == 1)
    }

    @Test func aLazySizeComesFromTheLookup() {
        let (store, _, _) = makeStore()
        store.sizeLookup = { _ in 1234 }
        store.mark(item("a", "2024-01-01", bytes: 0), reason: "Alles")
        #expect(store.items.first?.byteSize == 1234)
        #expect(store.totalCleanedBytes == 1234)
    }

    @Test func cleanedBytesSurviveForgetAndARestart() {
        let (store, url, defaults) = makeStore()
        store.mark(item("a", "2024-01-01", bytes: 2000), reason: "Op deze dag")
        store.forget(["a"])

        let reopened = TrashStore(fileURL: url, defaults: defaults)
        #expect(reopened.items.isEmpty)
        #expect(reopened.totalCleaned == 1)
        #expect(reopened.totalCleanedBytes == 2000)
    }

    @Test func aTrashFileFromAnEarlierVersionLoadsWithoutSizes() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("trash-\(UUID().uuidString).json")
        let old = #"[{"id":"a","markedDate":700000000,"reason":"Op deze dag"}]"#
        try Data(old.utf8).write(to: url)
        let defaults = UserDefaults(suiteName: "trash-tests-\(UUID().uuidString)")!

        let store = TrashStore(fileURL: url, defaults: defaults)
        #expect(store.items.map(\.id) == ["a"])
        #expect(store.items.first?.byteSize == nil)
        #expect(store.itemsBytes == 0)

        store.restore("a")
        #expect(store.totalCleanedBytes == 0)
    }
}

@MainActor
struct SizeStoreTests {
    @Test func aRecordedSizeIsUsedUntilTheItemIsEdited() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("sizes-\(UUID().uuidString).json")
        let store = SizeStore(fileURL: url)
        let original = item("a", "2024-01-01", bytes: 0, modified: Date(timeIntervalSince1970: 100))
        store.record(["a": 4096], for: [original])
        #expect(store.size(of: original) == 4096)

        let edited = item("a", "2024-01-01", bytes: 0, modified: Date(timeIntervalSince1970: 200))
        #expect(store.size(of: edited) == 0)
    }

    @Test func anAssetsOwnSizeWins() {
        let store = SizeStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent("sizes-\(UUID().uuidString).json"))
        #expect(store.size(of: item("nas", "2024-01-01", bytes: 77)) == 77)
    }
}
