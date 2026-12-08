import Foundation

/// Which Media controls a free user may use (specs/pro-unlock.md), the same rules as the
/// Android `ProGate`. Free is "Op deze dag" for today, photos only, as a deck; everything
/// else needs Pro. The rules ignore the photo source, so a NAS gets the same limits. A
/// pending payment is not Pro.
enum ProGate {
    static func allowsTab(_ state: ProState, _ tab: MediaTab) -> Bool {
        state.isPro || tab != .videos
    }

    static func allowsBrowse(_ state: ProState, _ browse: Browse) -> Bool {
        state.isPro || browse == .day
    }

    /// Previous/next period, the date picker and "Volgende" after finishing a set.
    static func allowsPeriodNavigation(_ state: ProState) -> Bool {
        state.isPro
    }

    static func allowsGrid(_ state: ProState) -> Bool {
        state.isPro
    }

    /// Discarding from Dubbelen; the scan and its results stay free.
    static func allowsDuplicateDiscard(_ state: ProState) -> Bool {
        state.isPro
    }

    /// The tab the Media screen actually shows: videos fall back to photos for a free user
    /// (or after a refund). Dubbelen stays reachable.
    static func effectiveTab(_ state: ProState, _ tab: MediaTab) -> MediaTab {
        allowsTab(state, tab) ? tab : .photos
    }

    /// The browse mode the Media screen actually uses: "Op deze dag" for a free user.
    static func effectiveBrowse(_ state: ProState, _ browse: Browse) -> Browse {
        state.isPro ? browse : .day
    }

    /// The date the Media screen shows: always today for a free user.
    static func effectiveDate(_ state: ProState, selected: Date, today: Date) -> Date {
        allowsPeriodNavigation(state) ? selected : today
    }
}
