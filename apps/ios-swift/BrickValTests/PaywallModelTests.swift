import Foundation
import RevenueCat
import SuperwallKit
import Testing
@testable import BrickVal

@MainActor
struct PaywallModelTests {
    @Test func loadingSelectsYearlyFirst() async {
        let harness = Harness()
        #expect(harness.model.phase == .loading)

        await harness.model.load()

        #expect(harness.model.phase == .ready(.sample))
        #expect(harness.model.selectedPlan?.period == .yearly)
    }

    @Test func pricesThatFailToLoadCanBeRetried() async {
        let harness = Harness()
        harness.store.offer = nil
        await harness.model.load()
        #expect(harness.model.phase == .failed)
        #expect(harness.model.selectedPlan == nil)

        harness.store.offer = .sample
        await harness.model.load()

        #expect(harness.model.phase == .ready(.sample))
        #expect(harness.model.selectedPlan?.period == .yearly)
    }

    @Test func purchaseBuysTheSelectedPlanAndCloses() async throws {
        let harness = Harness()
        await harness.model.load()
        harness.model.select(try #require(PaywallOffer.sample.monthly))

        await harness.model.purchase()

        #expect(harness.store.purchasedIDs == ["com.brickval.app.pro.monthly"])
        #expect(harness.closeReasons == [.purchased])
        #expect(harness.model.notice == nil)
        #expect(harness.model.activity == nil)
    }

    @Test func cancellingApplesSheetKeepsThePaywallOpenWithoutAnError() async {
        let harness = Harness()
        harness.store.purchaseResult = .cancelled
        await harness.model.load()

        await harness.model.purchase()

        #expect(harness.store.purchasedIDs.count == 1)
        #expect(harness.closeReasons.isEmpty)
        #expect(harness.model.notice == nil)
        #expect(harness.model.activity == nil)
    }

    @Test func closingApplesSheetBringsTheGiftAndBuyingItBuysTheGiftPlan() async {
        let harness = Harness()
        harness.store.offer = .sampleWithGift
        harness.store.purchaseResult = .cancelled
        await harness.model.load()
        #expect(harness.model.gift == nil)

        await harness.model.purchase()
        #expect(harness.model.gift == PaywallOffer.sampleWithGift.gift)
        #expect(harness.closeReasons.isEmpty)

        // Backing out of the gift's own payment leaves the gift open.
        await harness.model.purchase()
        #expect(harness.model.gift != nil)

        harness.store.purchaseResult = .purchased
        await harness.model.purchase()
        #expect(harness.store.purchasedIDs == ["com.brickval.app.pro.yearly", "gift", "gift"])
        #expect(harness.closeReasons == [.purchased])
    }

    @Test func theGiftAppearsOnlyOnce() async {
        let harness = Harness()
        harness.store.offer = .sampleWithGift
        harness.store.purchaseResult = .cancelled
        await harness.model.load()
        await harness.model.purchase()

        harness.model.closeGift()
        #expect(harness.model.gift == nil)
        #expect(harness.closeReasons.isEmpty, "Closing the gift returns to the paywall")

        await harness.model.purchase()
        #expect(harness.model.gift == nil)
        #expect(harness.store.purchasedIDs.last == "com.brickval.app.pro.yearly")

        let nextVisit = harness.makeModel()
        await nextVisit.load()
        await nextVisit.purchase()
        #expect(nextVisit.gift == nil)
    }

    @Test func onlyClosingApplesSheetBringsTheGift() async {
        let harness = Harness()
        harness.store.offer = .sampleWithGift
        await harness.model.load()
        for result in [PurchaseResult.pending, .failed(URLError(.notConnectedToInternet))] {
            harness.store.purchaseResult = result
            await harness.model.purchase()
            #expect(harness.model.gift == nil)
        }
        harness.model.close()
        #expect(harness.model.gift == nil)
    }

    /// PostHog and RevenueCat must be able to tell gift purchases from the rest.
    @Test func theGiftIsMeasuredAsAPaywallOfItsOwn() async {
        let harness = Harness()
        harness.store.offer = .sampleWithGift
        harness.store.purchaseResult = .cancelled
        await harness.model.load()
        let paywall = harness.model.screen
        #expect(paywall == .init(name: "collector_slab", viewID: harness.model.id))

        await harness.model.purchase()
        let gift = harness.model.screen
        #expect(gift.name == "gift_brick_box")
        #expect(gift.viewID != paywall.viewID)
        #expect(harness.giftChanges == [gift])

        harness.model.closeGift()
        #expect(harness.model.screen == paywall)
        #expect(harness.giftChanges == [gift, paywall])
    }

    @Test func pendingAndFailedPurchasesExplainWhatHappened() async {
        let harness = Harness()
        await harness.model.load()

        harness.store.purchaseResult = .pending
        await harness.model.purchase()
        #expect(harness.model.notice == BrickValLocalization.localized("Your purchase is pending approval."))

        let failure = PurchaseFailure.from(error: URLError(.notConnectedToInternet), productID: "yearly")
        harness.store.purchaseResult = .failed(failure)
        await harness.model.purchase()
        #expect(harness.model.notice == failure.errorDescription)
        #expect(harness.closeReasons.isEmpty)
    }

    @Test func purchaseBeforePricesLoadDoesNothing() async {
        let harness = Harness()
        await harness.model.purchase()
        #expect(harness.store.purchasedIDs.isEmpty)
    }

    @Test func aSecondTapDuringAPurchaseDoesNotBuyTwice() async {
        let harness = Harness()
        await harness.model.load()
        harness.store.whilePurchasing = {
            #expect(harness.model.activity == .purchasing)
            await harness.model.purchase()
            await harness.model.restore()
        }

        await harness.model.purchase()

        #expect(harness.store.purchasedIDs.count == 1)
        #expect(harness.store.restoreCount == 0)
    }

    @Test func restoreClosesOnlyWhenProIsActive() async {
        let harness = Harness()
        await harness.model.restore()
        #expect(harness.closeReasons.isEmpty)
        #expect(harness.model.notice == BrickValLocalization.localized("No active subscription found."))

        harness.isPro = true
        await harness.model.restore()
        #expect(harness.closeReasons == [.restored])
    }

    @Test func proArrivingAnotherWayClosesThePaywallOnce() async {
        let harness = Harness()
        harness.model.closeIfUnlocked()
        #expect(harness.closeReasons.isEmpty)

        harness.isPro = true
        harness.model.closeIfUnlocked()
        #expect(harness.closeReasons == [.unlocked])
    }

    @Test func proActivatingDuringAPurchaseIsReportedAsThatPurchase() async {
        let harness = Harness()
        await harness.model.load()
        harness.store.whilePurchasing = {
            harness.isPro = true
            harness.model.closeIfUnlocked()
        }

        await harness.model.purchase()

        #expect(harness.closeReasons == [.purchased])
    }

    @Test func failedRestoreIsExplainedButCancellingIsSilent() async {
        let harness = Harness()
        harness.store.restoreResult = .failed(URLError(.notConnectedToInternet))
        await harness.model.restore()
        #expect(harness.model.notice == BrickValLocalization.localized("We couldn't connect to the App Store. Check your connection and try again."))

        harness.model.notice = nil
        harness.store.restoreResult = .failed(RevenueCat.ErrorCode.purchaseCancelledError)
        await harness.model.restore()
        #expect(harness.model.notice == nil)
        #expect(harness.closeReasons.isEmpty)
    }
}

@MainActor
private final class Harness {
    let store = FakePaywallStore()
    var isPro = false
    private(set) var closeReasons: [PaywallModel.CloseReason] = []
    private(set) var giftChanges: [PaywallModel.Screen] = []
    private let defaults = UserDefaults(suiteName: "PaywallModelTests.\(UUID().uuidString)")!
    private(set) lazy var model = makeModel()

    func makeModel() -> PaywallModel {
        PaywallModel(
            placement: .onboardingHardAccess,
            store: store,
            showsOfferCode: true,
            defaults: defaults,
            isPro: { [unowned self] in isPro },
            onClose: { [unowned self] in closeReasons.append($0) },
            onGiftChange: { [unowned self] in giftChanges.append(model.screen) },
            onRedeem: {}
        )
    }
}

@MainActor
final class FakePaywallStore: PaywallStore {
    var offer: PaywallOffer? = .sample
    var purchaseResult: PurchaseResult = .purchased
    var restoreResult: RestorationResult = .restored
    var whilePurchasing: (() async -> Void)?
    private(set) var purchasedIDs: [String] = []
    private(set) var restoreCount = 0

    func paywallOffer() async throws -> PaywallOffer {
        guard let offer else { throw URLError(.notConnectedToInternet) }
        return offer
    }

    func purchase(productID: String) async -> PurchaseResult {
        purchasedIDs.append(productID)
        await whilePurchasing?()
        return purchaseResult
    }

    func restorePurchases() async -> RestorationResult {
        restoreCount += 1
        return restoreResult
    }
}

extension PaywallOffer {
    static let sample = PaywallOffer(
        yearly: PaywallPlan(id: "com.brickval.app.pro.yearly", period: .yearly, price: 49.99, localizedPrice: "$49.99", trial: .available(days: 7)),
        monthly: PaywallPlan(id: "com.brickval.app.pro.monthly", period: .monthly, price: 5.99, localizedPrice: "$5.99", trial: nil)
    )

    static let sampleWithGift = PaywallOffer(
        yearly: sample.yearly,
        monthly: sample.monthly,
        gift: GiftOffer(
            plan: PaywallPlan(id: "gift", period: .yearly, price: 39.99, localizedPrice: "$39.99", trial: .available(days: 7)),
            twelveMonthsPrice: "$71.88",
            savingsPercent: 44
        )
    )
}
