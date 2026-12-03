import StoreKit
import SwiftUI

/// PhotoCleaner Pro through StoreKit 2 (specs/pro-unlock.md, iOS step 9b): one
/// non-consumable `pro_lifetime`. The state starts from the cache so the first screen never
/// waits for the store; StoreKit's answer then replaces it and is cached again.
@MainActor
final class ProStore: ObservableObject {
    enum Availability: Equatable {
        case loading, available, unavailable
    }

    @Published private(set) var state: ProState
    @Published private(set) var product: Product?
    @Published private(set) var availability: Availability = .loading
    @Published private(set) var isPurchasing = false
    /// The Pro sheet, shown by `RootView` when a locked control is tapped.
    @Published var isSheetPresented = false

    private let cache: EntitlementStore
    private var hasPendingPurchase: Bool
    private var updatesTask: Task<Void, Never>?
    /// DEBUG-only fixed state for simulator screenshots (`PRO_PREVIEW` = `free` or `pro`).
    private let previewState: ProState?

    init(cache: EntitlementStore = .standard(), listenForUpdates: Bool = true) {
        self.cache = cache
        #if DEBUG
            // Environment (`SIMCTL_CHILD_PRO_PREVIEW`) or launch argument (`-PRO_PREVIEW free`).
            let preview = ProcessInfo.processInfo.environment["PRO_PREVIEW"]
                ?? UserDefaults.standard.string(forKey: "PRO_PREVIEW")
            previewState = preview.flatMap(ProState.init(rawValue:))
        #else
            previewState = nil
        #endif
        let cached = cache.load()
        state = previewState ?? cached
        hasPendingPurchase = cached == .pending
        if listenForUpdates, previewState == nil {
            updatesTask = Task { [weak self] in
                for await update in StoreKit.Transaction.updates {
                    await self?.handle(update)
                }
            }
        }
    }

    deinit {
        updatesTask?.cancel()
    }

    /// Opens the Pro sheet and loads the price if it is not known yet.
    func showSheet() {
        Haptics.tap()
        isSheetPresented = true
        Task { await loadProduct() }
    }

    func loadProduct() async {
        if product != nil {
            availability = .available
            return
        }
        availability = .loading
        do {
            product = try await Product.products(for: [ProEntitlement.productID]).first
            availability = product == nil ? .unavailable : .available
        } catch {
            availability = .unavailable
        }
    }

    /// Asks StoreKit which products the user owns (also after a refund, a family member's
    /// purchase or a reinstall) and caches the result.
    func refresh() async {
        guard previewState == nil else { return }
        var transactions: [StoreTransaction] = []
        for await result in StoreKit.Transaction.currentEntitlements {
            transactions.append(Self.reduce(result))
        }
        apply(ProEntitlement.resolve(transactions, hasPendingPurchase: hasPendingPurchase))
    }

    func purchase() async {
        guard let product, !isPurchasing else { return }
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            switch try await product.purchase() {
            case let .success(verification):
                if case let .verified(transaction) = verification {
                    await transaction.finish()
                }
                hasPendingPurchase = false
                await refresh()
                if state.isPro {
                    Haptics.success()
                    isSheetPresented = false
                }
            case .pending:
                hasPendingPurchase = true
                await refresh()
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            // The store refused or could not be reached: nothing changes (AC 12).
        }
    }

    /// "Aankopen herstellen": syncs with the App Store (may ask to sign in), then refreshes.
    func restore() async {
        try? await AppStore.sync()
        await refresh()
    }

    private func handle(_ result: VerificationResult<StoreKit.Transaction>) async {
        if case let .verified(transaction) = result {
            if transaction.productID == ProEntitlement.productID {
                hasPendingPurchase = false
            }
            await transaction.finish()
        }
        await refresh()
    }

    private func apply(_ newState: ProState) {
        state = newState
        cache.save(newState)
    }

    nonisolated static func reduce(_ result: VerificationResult<StoreKit.Transaction>) -> StoreTransaction {
        switch result {
        case let .verified(transaction):
            return StoreTransaction(productID: transaction.productID, isVerified: true,
                                    isRevoked: transaction.revocationDate != nil)
        case let .unverified(transaction, _):
            return StoreTransaction(productID: transaction.productID, isVerified: false,
                                    isRevoked: transaction.revocationDate != nil)
        }
    }
}
