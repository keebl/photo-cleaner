import Foundation
@testable import PhotoCleaner
import Testing

/// Pro entitlement, gate and cache rules (specs/pro-unlock.md, iOS step 9a).
struct ProEntitlementTests {
    private func tx(_ id: String = ProEntitlement.productID, verified: Bool = true, revoked: Bool = false) -> StoreTransaction {
        StoreTransaction(productID: id, isVerified: verified, isRevoked: revoked)
    }

    @Test func aVerifiedPurchaseIsPro() {
        #expect(ProEntitlement.resolve([tx()], hasPendingPurchase: false) == .pro)
    }

    @Test func noTransactionsIsFree() {
        #expect(ProEntitlement.resolve([], hasPendingPurchase: false) == .free)
    }

    @Test func aRefundedPurchaseIsFree() {
        #expect(ProEntitlement.resolve([tx(revoked: true)], hasPendingPurchase: false) == .free)
    }

    @Test func anUnverifiedTransactionDoesNotUnlock() {
        #expect(ProEntitlement.resolve([tx(verified: false)], hasPendingPurchase: false) == .free)
    }

    @Test func anotherProductDoesNotUnlock() {
        #expect(ProEntitlement.resolve([tx("tip_jar")], hasPendingPurchase: false) == .free)
    }

    @Test func aPendingPurchaseIsPendingNotPro() {
        let state = ProEntitlement.resolve([], hasPendingPurchase: true)
        #expect(state == .pending)
        #expect(!state.isPro)
    }

    @Test func ownershipWinsOverAPendingPurchase() {
        #expect(ProEntitlement.resolve([tx()], hasPendingPurchase: true) == .pro)
    }
}

struct ProGateTests {
    @Test func freeUserGetsTodaysPhotosAsADeckOnly() {
        #expect(ProGate.allowsTab(.free, .photos))
        #expect(ProGate.allowsTab(.free, .duplicates))
        #expect(!ProGate.allowsTab(.free, .videos))
        #expect(ProGate.allowsBrowse(.free, .day))
        #expect(!ProGate.allowsBrowse(.free, .random))
        #expect(!ProGate.allowsBrowse(.free, .month))
        #expect(!ProGate.allowsBrowse(.free, .year))
        #expect(!ProGate.allowsPeriodNavigation(.free))
        #expect(!ProGate.allowsGrid(.free))
        #expect(!ProGate.allowsDuplicateDiscard(.free))
    }

    @Test func pendingIsTreatedAsFree() {
        #expect(!ProGate.allowsTab(.pending, .videos))
        #expect(!ProGate.allowsGrid(.pending))
        #expect(!ProGate.allowsDuplicateDiscard(.pending))
    }

    @Test func proUnlocksEverything() {
        for browse in Browse.allCases {
            #expect(ProGate.allowsBrowse(.pro, browse))
        }
        for tab in MediaTab.allCases {
            #expect(ProGate.allowsTab(.pro, tab))
        }
        #expect(ProGate.allowsPeriodNavigation(.pro))
        #expect(ProGate.allowsGrid(.pro))
        #expect(ProGate.allowsDuplicateDiscard(.pro))
    }

    @Test func storedProChoicesFallBackForAFreeUser() {
        let today = Date(timeIntervalSince1970: 1_764_547_200)
        let otherDay = Date(timeIntervalSince1970: 1_700_000_000)
        #expect(ProGate.effectiveTab(.free, .videos) == .photos)
        #expect(ProGate.effectiveTab(.free, .duplicates) == .duplicates)
        #expect(ProGate.effectiveBrowse(.free, .year) == .day)
        #expect(ProGate.effectiveDate(.free, selected: otherDay, today: today) == today)
        #expect(ProGate.effectiveTab(.pro, .videos) == .videos)
        #expect(ProGate.effectiveBrowse(.pro, .year) == .year)
        #expect(ProGate.effectiveDate(.pro, selected: otherDay, today: today) == otherDay)
    }
}

struct EntitlementStoreTests {
    private func tempStore() -> EntitlementStore {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        return EntitlementStore(fileURL: dir.appendingPathComponent("pro-entitlement.json"))
    }

    @Test func missingCacheIsFree() {
        #expect(tempStore().load() == .free)
    }

    @Test func savedStateSurvivesAReload() {
        let store = tempStore()
        store.save(.pro)
        #expect(EntitlementStore(fileURL: store.fileURL).load() == .pro)
        store.save(.free)
        #expect(store.load() == .free)
    }

    @Test func corruptCacheIsFree() throws {
        let store = tempStore()
        store.save(.pro)
        try Data("not json".utf8).write(to: store.fileURL)
        #expect(store.load() == .free)
    }

    @Test func unknownStateInCacheIsFree() throws {
        let store = tempStore()
        store.save(.pro)
        try Data(#"{"state":"lifetime"}"#.utf8).write(to: store.fileURL)
        #expect(store.load() == .free)
    }

    @Test func cacheIsExcludedFromBackup() throws {
        let store = tempStore()
        store.save(.pro)
        let values = try store.fileURL.resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(values.isExcludedFromBackup == true)
    }
}
