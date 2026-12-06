import AVFoundation
import Foundation
@testable import PhotoCleaner
import Testing
import UIKit

/// The trash, keep list and permanent delete decide which of the user's own photos are deleted
/// (STATUS.md risk 1). Parity with Android's TrashStoreTest and KeepStoreTest.

private let start = Date(timeIntervalSince1970: 1_772_359_200) // 2026-03-01 10:00 UTC
private let day: TimeInterval = 86400

private func photo(_ id: String) -> PhotoAsset {
    PhotoAsset(
        id: id,
        creationDate: start,
        modificationDate: nil,
        pixelWidth: 4000,
        pixelHeight: 3000,
        byteSize: 1000,
        filename: nil
    )
}

/// A fresh folder per test, so no test sees another's files.
private func temporaryFile(_ name: String) -> URL {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder.appendingPathComponent(name)
}

/// A movable clock the store reads on every call.
private final class TestClock {
    var now: Date
    init(_ now: Date) { self.now = now }
}

@MainActor
struct TrashStoreTests {
    private let fileURL = temporaryFile("trash.json")
    private let defaults: UserDefaults
    private let clock = TestClock(start)
    private let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    init() {
        let suite = "TrashStoreTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
    }

    private func store() -> TrashStore {
        let clock = clock
        return TrashStore(fileURL: fileURL, defaults: defaults, calendar: utc, now: { clock.now })
    }

    @Test func markAddsTheItemWithTodaysDateAndCountsIt() throws {
        let trash = store()

        trash.mark(photo("a"), reason: "Op deze dag")

        let item = try #require(trash.items.first)
        #expect(trash.items.count == 1)
        #expect(item.id == "a")
        #expect(item.markedDate == start)
        #expect(item.reason == "Op deze dag")
        #expect(trash.contains("a"))
        #expect(trash.trashedIDs == ["a"])
        #expect(trash.totalCleaned == 1)
    }

    @Test func markingTheSamePhotoTwiceIsIgnored() {
        let trash = store()

        trash.mark(photo("a"), reason: "Dubbel")
        trash.mark(photo("a"), reason: "Dubbel")

        #expect(trash.items.count == 1)
        #expect(trash.totalCleaned == 1)
    }

    @Test func restoreRemovesTheItemAndUncountsIt() {
        let trash = store()
        trash.mark(photo("a"), reason: "Dubbel")
        trash.mark(photo("b"), reason: "Dubbel")

        trash.restore("a")

        #expect(!trash.contains("a"))
        #expect(trash.items.map(\.id) == ["b"])
        #expect(trash.totalCleaned == 1)
    }

    @Test func restoringAnUnknownIDChangesNothing() {
        let trash = store()
        trash.mark(photo("a"), reason: "Dubbel")

        trash.restore("zzz")

        #expect(trash.items.count == 1)
        #expect(trash.totalCleaned == 1)
    }

    @Test func forgetRemovesItemsButKeepsTheLifetimeCounter() {
        let trash = store()
        trash.mark(photo("a"), reason: "Dubbel")
        trash.mark(photo("b"), reason: "Dubbel")

        trash.forget(["a", "b"])

        #expect(trash.items.isEmpty)
        #expect(trash.totalCleaned == 2)
    }

    @Test func retentionIs30Days() {
        #expect(store().retentionDays == 30)
    }

    @Test func daysLeftCountsDownAndStopsAtZero() throws {
        let trash = store()
        trash.mark(photo("a"), reason: "Dubbel")
        let item = try #require(trash.items.first)

        #expect(trash.daysLeft(for: item) == 30)
        clock.now = start.addingTimeInterval(1)
        #expect(trash.daysLeft(for: item) == 29)
        clock.now = start.addingTimeInterval(29 * day)
        #expect(trash.daysLeft(for: item) == 1)
        clock.now = start.addingTimeInterval(30 * day)
        #expect(trash.daysLeft(for: item) == 0)
        clock.now = start.addingTimeInterval(45 * day)
        #expect(trash.daysLeft(for: item) == 0)
    }

    @Test func onlyItemsPastTheRetentionPeriodHaveExpired() {
        let trash = store()
        trash.mark(photo("old"), reason: "Dubbel")
        clock.now = start.addingTimeInterval(10 * day)
        trash.mark(photo("new"), reason: "Dubbel")

        clock.now = start.addingTimeInterval(30 * day - 1)
        #expect(trash.expiredItems.isEmpty)

        clock.now = start.addingTimeInterval(30 * day)
        #expect(trash.expiredItems.map(\.id) == ["old"])
    }

    @Test func itemsAndCounterSurviveARestart() {
        let first = store()
        first.mark(photo("a"), reason: "Dubbel")
        first.mark(photo("b"), reason: "Lijkend")
        first.restore("b")

        let reopened = store()

        #expect(reopened.items.map(\.id) == ["a"])
        #expect(reopened.items.first?.markedDate == start)
        #expect(reopened.items.first?.reason == "Dubbel")
        #expect(reopened.totalCleaned == 1)
    }

    @Test func aCorruptFileStartsWithAnEmptyTrash() throws {
        try Data("{not json".utf8).write(to: fileURL)

        let trash = store()

        #expect(trash.items.isEmpty)
        #expect(trash.expiredItems.isEmpty)
    }
}

@MainActor
struct KeepStoreTests {
    private let fileURL = temporaryFile("kept.json")

    @Test func keepAndUnkeep() {
        let keep = KeepStore(fileURL: fileURL)

        keep.keep("a")
        keep.keep("b")
        keep.unkeep("a")

        #expect(!keep.contains("a"))
        #expect(keep.contains("b"))
        #expect(keep.ids == ["b"])
    }

    @Test func resetForgetsEveryChoice() {
        let keep = KeepStore(fileURL: fileURL)
        keep.keep("a")
        keep.keep("b")

        keep.reset()

        #expect(keep.ids.isEmpty)
        #expect(KeepStore(fileURL: fileURL).ids.isEmpty)
    }

    @Test func choicesSurviveARestart() {
        let first = KeepStore(fileURL: fileURL)
        first.keep("a")
        first.keep("b")
        first.unkeep("b")

        #expect(KeepStore(fileURL: fileURL).ids == ["a"])
    }

    @Test func aCorruptFileStartsEmpty() throws {
        try Data("[1, 2".utf8).write(to: fileURL)

        #expect(KeepStore(fileURL: fileURL).ids.isEmpty)
    }
}

/// A source that holds a fixed set of photos and records what it was asked to delete.
private final class FakeSource: PhotoSource {
    enum Failure: Error { case cancelled }

    var photos: [PhotoAsset]
    var deleteError: Error?
    private(set) var deleted: [[String]] = []

    init(_ photos: [PhotoAsset]) {
        self.photos = photos
    }

    var displayName: String {
        "Fake"
    }

    func fetchAllPhotos() async -> [PhotoAsset] {
        photos
    }

    func assets(withIDs ids: [String]) async -> [PhotoAsset] {
        photos.filter { ids.contains($0.id) }
    }

    func invalidateCache() {}

    func flushCaches() {}

    func fetchPhotos(onMonth _: Int, day _: Int) async -> [PhotoAsset] {
        []
    }

    func loadThumbnail(for _: PhotoAsset, targetSize _: CGSize) async -> UIImage? {
        nil
    }

    func cachedThumbnail(for _: PhotoAsset, targetSize _: CGSize) -> UIImage? {
        nil
    }

    func preload(_: [PhotoAsset], targetSize _: CGSize) {}

    func playerItem(for _: PhotoAsset) async -> AVPlayerItem? {
        nil
    }

    func shareItems(for _: PhotoAsset) async -> [Any] {
        []
    }

    func perceptualHash(for _: PhotoAsset) async -> UInt64? {
        nil
    }

    func byteSizes(for _: [PhotoAsset]) async -> [String: Int64] {
        [:]
    }

    func delete(_ assets: [PhotoAsset]) async throws {
        if let deleteError { throw deleteError }
        deleted.append(assets.map(\.id))
        let gone = Set(assets.map(\.id))
        photos.removeAll { gone.contains($0.id) }
    }
}

@MainActor
struct PermanentDeleteTests {
    private let clock = TestClock(start)
    private let trash: TrashStore

    init() {
        let suite = "PermanentDeleteTests-\(UUID().uuidString)"
        let clock = clock
        trash = TrashStore(
            fileURL: temporaryFile("trash.json"),
            defaults: UserDefaults(suiteName: suite)!,
            now: { clock.now }
        )
    }

    @Test func deletesOnlyTheGivenItemsFromTheSourceAndForgetsThem() async {
        let source = FakeSource([photo("a"), photo("b"), photo("c")])
        trash.mark(photo("a"), reason: "Dubbel")
        trash.mark(photo("b"), reason: "Dubbel")
        let vm = TrashViewModel(source: source)
        await vm.load(ids: trash.items.map(\.id))

        let onlyA = trash.items.filter { $0.id == "a" }
        await vm.permanentlyDelete(onlyA, from: trash)

        #expect(source.deleted == [["a"]])
        #expect(source.photos.map(\.id) == ["b", "c"])
        #expect(trash.items.map(\.id) == ["b"])
        #expect(vm.errorMessage == nil)
    }

    @Test func emptyingExpiredItemsLeavesRecentOnesInTheSource() async {
        let source = FakeSource([photo("old"), photo("new")])
        trash.mark(photo("old"), reason: "Dubbel")
        clock.now = start.addingTimeInterval(10 * day)
        trash.mark(photo("new"), reason: "Dubbel")
        clock.now = start.addingTimeInterval(30 * day)
        let vm = TrashViewModel(source: source)
        await vm.load(ids: trash.items.map(\.id))

        await vm.permanentlyDelete(trash.expiredItems, from: trash)

        #expect(source.deleted == [["old"]])
        #expect(trash.items.map(\.id) == ["new"])
    }

    @Test func aCancelledOrFailedDeleteKeepsEverythingInTheTrash() async {
        let source = FakeSource([photo("a"), photo("b")])
        source.deleteError = FakeSource.Failure.cancelled
        trash.mark(photo("a"), reason: "Dubbel")
        trash.mark(photo("b"), reason: "Dubbel")
        let vm = TrashViewModel(source: source)
        await vm.load(ids: trash.items.map(\.id))

        await vm.permanentlyDelete(trash.items, from: trash)

        #expect(source.photos.count == 2)
        #expect(trash.items.map(\.id) == ["a", "b"])
        #expect(vm.errorMessage != nil)
    }

    @Test func itemsAlreadyGoneFromTheSourceAreForgottenWithoutADelete() async {
        let source = FakeSource([])
        trash.mark(photo("gone"), reason: "Dubbel")
        let vm = TrashViewModel(source: source)
        await vm.load(ids: trash.items.map(\.id))

        await vm.permanentlyDelete(trash.items, from: trash)

        #expect(source.deleted.isEmpty)
        #expect(trash.items.isEmpty)
    }

    @Test func photosNotLoadedYetAreStillDeletedNotJustForgotten() async {
        let source = FakeSource([photo("a"), photo("b")])
        trash.mark(photo("a"), reason: "Dubbel")
        let vm = TrashViewModel(source: source)

        // "Leeg" before load(ids:) finished: the photo must leave the source too, or it would
        // drop out of the trash while staying in the library.
        await vm.permanentlyDelete(trash.items, from: trash)

        #expect(source.deleted == [["a"]])
        #expect(source.photos.map(\.id) == ["b"])
        #expect(trash.items.isEmpty)
    }
}
