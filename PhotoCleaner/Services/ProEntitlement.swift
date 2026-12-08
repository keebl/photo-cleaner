import Foundation

/// Whether the user owns PhotoCleaner Pro (specs/pro-unlock.md).
enum ProState: String, Codable {
    case free, pending, pro

    var isPro: Bool {
        self == .pro
    }
}

/// One transaction from StoreKit, reduced to what the entitlement needs so the rules can be
/// tested without the store.
struct StoreTransaction: Equatable {
    let productID: String
    /// StoreKit verified the transaction's signature.
    let isVerified: Bool
    /// Refunded or revoked (also: family sharing turned off).
    let isRevoked: Bool
}

/// Pure rules from the store's answer to the Pro entitlement.
enum ProEntitlement {
    /// The one non-consumable product, the same id as on Google Play.
    static let productID = "pro_lifetime"

    /// PRO when a verified, unrevoked transaction for the product exists; PENDING while a
    /// purchase waits for approval (Ask to Buy, a slow payment); FREE otherwise.
    static func resolve(_ transactions: [StoreTransaction], hasPendingPurchase: Bool) -> ProState {
        let owned = transactions.contains { $0.productID == productID && $0.isVerified && !$0.isRevoked }
        if owned {
            return .pro
        }
        return hasPendingPurchase ? .pending : .free
    }
}
