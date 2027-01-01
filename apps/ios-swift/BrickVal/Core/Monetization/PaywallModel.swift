import Foundation
import Observation
import SuperwallKit

/// Where the paywall gets its prices and sends purchases.
@MainActor
protocol PaywallStore: AnyObject {
    func paywallOffer() async throws -> PaywallOffer
    func purchase(productID: String) async -> PurchaseResult
    func restorePurchases() async -> RestorationResult
}

/// Shows the paywall over whatever is on screen.
@MainActor
protocol PaywallPresenting: AnyObject {
    func present(_ model: PaywallModel) -> Bool
    /// Returns once the paywall has left the screen.
    func dismiss() async
}

@Observable
@MainActor
final class PaywallModel {
    enum Phase: Equatable {
        case loading
        case ready(PaywallOffer)
        case failed
    }

    enum Activity: Equatable {
        case purchasing
        case restoring
    }

    enum CloseReason: String, Sendable {
        case manualClose
        case purchased
        case restored
        case offerCode
        case purchaseRestricted
        /// Pro arrived another way, such as an approved Ask to Buy request.
        case unlocked

        var grantsPro: Bool {
            switch self {
            case .purchased, .restored, .unlocked: true
            case .manualClose, .offerCode, .purchaseRestricted: false
            }
        }
    }

    /// A design as PostHog and RevenueCat know it.
    struct Screen: Equatable {
        let name: String
        let viewID: String
    }

    /// Names each design in PostHog and RevenueCat. Change it whenever the design
    /// changes, or the old and new results are counted together.
    nonisolated static let analyticsName = "collector_slab"
    nonisolated static let giftAnalyticsName = "gift_brick_box"
    private static let giftShownKey = "brickvalue_gift_offer_shown"

    nonisolated let id = UUID().uuidString
    let placement: ProPlacement
    let showsOfferCode: Bool
    private(set) var phase: Phase = .loading
    private(set) var selectedPlan: PaywallPlan?
    private(set) var activity: Activity?
    /// On screen over the paywall. Appears once, after someone closes Apple's payment sheet.
    private(set) var gift: GiftOffer?
    /// Shown as an alert. Cancelling Apple's sheet stays silent.
    var notice: String?

    @ObservationIgnored private let store: any PaywallStore
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let proStatus: @MainActor () -> Bool
    @ObservationIgnored private let onClose: @MainActor (CloseReason) -> Void
    @ObservationIgnored private let onGiftChange: @MainActor () -> Void
    @ObservationIgnored private let onRedeem: @MainActor () -> Void

    init(
        placement: ProPlacement,
        store: any PaywallStore,
        showsOfferCode: Bool,
        defaults: UserDefaults = .standard,
        isPro: @escaping @MainActor () -> Bool,
        onClose: @escaping @MainActor (CloseReason) -> Void,
        onGiftChange: @escaping @MainActor () -> Void,
        onRedeem: @escaping @MainActor () -> Void
    ) {
        self.placement = placement
        self.showsOfferCode = showsOfferCode
        self.store = store
        self.defaults = defaults
        proStatus = isPro
        self.onClose = onClose
        self.onGiftChange = onGiftChange
        self.onRedeem = onRedeem
    }

    var isPro: Bool { proStatus() }

    var giftScreen: Screen { Screen(name: Self.giftAnalyticsName, viewID: "\(id)-gift") }

    /// What is on show. Purchases started from it carry its name.
    var screen: Screen { gift == nil ? Screen(name: Self.analyticsName, viewID: id) : giftScreen }

    func load() async {
        phase = .loading
        do {
            let offer = try await store.paywallOffer()
            selectedPlan = offer.plans.first
            phase = .ready(offer)
        } catch {
            selectedPlan = nil
            phase = .failed
        }
    }

    func select(_ plan: PaywallPlan) {
        guard activity == nil else { return }
        selectedPlan = plan
    }

    func purchase() async {
        guard activity == nil, let plan = gift?.plan ?? selectedPlan else { return }
        activity = .purchasing
        defer { activity = nil }
        switch await store.purchase(productID: plan.id) {
        case .purchased: onClose(.purchased)
        case .cancelled: openGift()
        case .pending: notice = BrickValLocalization.localized("Your purchase is pending approval.")
        case .failed(let error): notice = error.localizedDescription
        }
    }

    private func openGift() {
        guard case .ready(let offer) = phase, let offered = offer.gift, !defaults.bool(forKey: Self.giftShownKey) else { return }
        defaults.set(true, forKey: Self.giftShownKey)
        gift = offered
        onGiftChange()
    }

    func closeGift() {
        gift = nil
        onGiftChange()
    }

    func restore() async {
        guard activity == nil else { return }
        activity = .restoring
        defer { activity = nil }
        switch await store.restorePurchases() {
        case .restored where isPro:
            onClose(.restored)
        case .restored:
            notice = BrickValLocalization.localized("No active subscription found.")
        case .failed(let error):
            if let error, PurchaseFailure.from(error: error, productID: "restore").category == .cancelled { return }
            notice = BrickValLocalization.localized("We couldn't connect to the App Store. Check your connection and try again.")
        }
    }

    func closeIfUnlocked() {
        guard isPro, activity == nil else { return }
        onClose(.unlocked)
    }

    func redeem() { onRedeem() }

    func close() { onClose(.manualClose) }
}
