import Foundation
@testable import PhotoCleaner
import StoreKit
import StoreKitTest
import Testing

/// ProStore against StoreKit's local test environment (`Products.storekit`), iOS step 9b.
/// Serialized: one `SKTestSession` at a time.
@MainActor
@Suite(.serialized)
struct ProStoreTests {
    private let session: SKTestSession
    private let cacheURL: URL

    init() async throws {
        session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        // Clearing applies asynchronously; start only once the previous test's purchase is gone.
        for _ in 0 ..< 20 where await Self.ownsAnything() {
            try await Task.sleep(for: .milliseconds(100))
        }
        cacheURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("pro-entitlement.json")
    }

    private static func ownsAnything() async -> Bool {
        for await _ in StoreKit.Transaction.currentEntitlements {
            return true
        }
        return false
    }

    private func makeStore() -> ProStore {
        ProStore(cache: EntitlementStore(fileURL: cacheURL), listenForUpdates: false)
    }

    @Test func loadsTheProductWithItsPrice() async {
        let store = makeStore()
        await store.loadProduct()
        #expect(store.availability == .available)
        #expect(store.product?.id == ProEntitlement.productID)
    }

    @Test func aPurchaseUnlocksProAndIsCached() async {
        let store = makeStore()
        await store.loadProduct()
        store.isSheetPresented = true
        await store.purchase()
        #expect(store.state == .pro)
        #expect(!store.isSheetPresented)
        #expect(EntitlementStore(fileURL: cacheURL).load() == .pro)
    }

    @Test func askToBuyIsPendingNotPro() async {
        session.askToBuyEnabled = true
        let store = makeStore()
        await store.loadProduct()
        await store.purchase()
        #expect(store.state == .pending)
    }

    @Test func aRefundLocksProAgain() async throws {
        let store = makeStore()
        await store.loadProduct()
        await store.purchase()
        #expect(store.state == .pro)
        let transaction = try #require(session.allTransactions().first)
        try session.refundTransaction(identifier: UInt(transaction.identifier))
        // The test store applies the refund asynchronously; give it a moment.
        for _ in 0 ..< 20 where store.state != .free {
            try await Task.sleep(for: .milliseconds(100))
            await store.refresh()
        }
        #expect(store.state == .free)
    }

    @Test func aFreshInstallFindsAnEarlierPurchase() async {
        let first = makeStore()
        await first.loadProduct()
        await first.purchase()
        // A new store with an empty cache, as after a reinstall.
        let reinstalled = ProStore(
            cache: EntitlementStore(fileURL: cacheURL.deletingLastPathComponent().appendingPathComponent("other.json")),
            listenForUpdates: false
        )
        #expect(reinstalled.state == .free)
        await reinstalled.refresh()
        #expect(reinstalled.state == .pro)
    }

    @Test func aFailingStoreChangesNothing() async {
        let store = makeStore()
        await store.loadProduct()
        session.failTransactionsEnabled = true
        await store.purchase()
        #expect(store.state == .free)
    }
}
