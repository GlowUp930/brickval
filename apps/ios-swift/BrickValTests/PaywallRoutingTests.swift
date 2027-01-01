import Foundation
import RevenueCat
import StoreKit
import SwiftUI
import Testing
import UIKit
@testable import BrickVal

@MainActor
struct PaywallRoutingTests {
    @Test func upgradeShowsVisibleFallbackWhenPurchaseServicesAreUnavailable() {
        let coordinator = AppSDKCoordinator(
            entitlementStore: EntitlementStore(defaults: testDefaults()),
            purchaseServicesEnabled: false
        )

        #expect(coordinator.superwallConfigured == false)
        #expect(coordinator.presentUpgrade(placement: .subscriptionUpgrade))
        #expect(coordinator.showsSubscriptionFallback)
    }

    @Test func upgradeOpensTheBuiltInPaywall() async throws {
        let harness = PaywallHarness()

        #expect(harness.coordinator.presentUpgrade(placement: .subscriptionUpgrade))

        let paywall = try #require(harness.coordinator.paywall)
        #expect(harness.presenter.presented.map(\.id) == [paywall.id])
        #expect(paywall.placement == .onboardingHardAccess)
        #expect(harness.coordinator.showsSubscriptionFallback == false)
    }

    @Test func aSecondRequestDoesNotStackAnotherPaywall() {
        let harness = PaywallHarness()
        harness.coordinator.presentUpgrade(placement: .subscriptionUpgrade)
        harness.coordinator.presentUpgrade(placement: .subscriptionUpgrade)
        #expect(harness.presenter.presented.count == 1)
    }

    @Test func closingThePaywallRunsManualDismissalButNotTheProFeature() async throws {
        let harness = PaywallHarness()
        var dismissals = 0
        harness.coordinator.presentUpgrade(placement: .subscriptionUpgrade, manualDismissal: { dismissals += 1 })
        try #require(harness.coordinator.paywall).close()
        await harness.presenter.waitForDismissal()
        #expect(harness.coordinator.paywall == nil)
        #expect(dismissals == 1)

        var unlocked = 0
        harness.coordinator.presentProFeature(placement: .bulkScanAttempt) { unlocked += 1 }
        try #require(harness.coordinator.paywall).close()
        await harness.presenter.waitForDismissal()
        #expect(harness.coordinator.paywall == nil)
        #expect(unlocked == 0)
    }

    @Test func buyingFromAProFeatureClosesThePaywallThenRunsTheFeature() async throws {
        let harness = PaywallHarness()
        var paywallOpenWhenUnlocked: Bool?
        harness.coordinator.presentProFeature(placement: .bulkScanAttempt) {
            paywallOpenWhenUnlocked = harness.presenter.isPresenting
        }
        let paywall = try #require(harness.coordinator.paywall)
        #expect(paywall.placement == .bulkScanAttempt)
        await paywall.load()
        await paywall.purchase()
        await harness.presenter.waitForDismissal()

        #expect(paywallOpenWhenUnlocked == false)
    }

    @Test func redeemingACodeClosesThePaywallBeforeApplesSheetOpens() async throws {
        let harness = PaywallHarness()
        harness.presenter.holdsDismissal = true
        harness.coordinator.presentUpgrade(placement: .subscriptionUpgrade)

        try #require(harness.coordinator.paywall).redeem()
        await Task.yield()
        #expect(harness.coordinator.offerCodeRedemptionState == .preparing)

        harness.presenter.finishDismissal()
        await harness.presenter.waitForDismissal()
        #expect(harness.coordinator.paywall == nil)
        #expect(harness.coordinator.offerCodeRedemptionState == .presenting)
    }

    @Test func aPaywallThatCannotBeShownExplainsWhy() {
        let harness = PaywallHarness()
        harness.presenter.canPresent = false

        harness.coordinator.presentUpgrade(placement: .subscriptionUpgrade)

        #expect(harness.coordinator.paywall == nil)
        #expect(harness.coordinator.paywallPresentationError == BrickValLocalization.localized("We couldn't load the upgrade options. Please try again."))
    }

    /// The access screen opens the paywall by itself, often while the sign-in sheet is still closing.
    @Test(arguments: SheetTiming.allCases)
    func aPaywallOpenedAroundAClosingSheetCanStillBeClosed(timing: SheetTiming) async throws {
        let screen = try TestScreen()
        defer { screen.tearDown() }
        let harness = PaywallHarness(presenter: PaywallPresenter())
        await screen.showSheet()

        if timing == .sheetClosesFirst { screen.root.dismiss(animated: true) }
        try screen.openPaywall(with: harness.coordinator)
        if timing == .paywallOpensFirst { screen.root.dismiss(animated: true) }
        await screen.wait { screen.root.presentedViewController == nil && screen.isShowingPaywall }

        #expect(screen.isShowingPaywall)
        #expect(harness.coordinator.paywallPresentationError == nil)
        try #require(harness.coordinator.paywall).close()
        await screen.wait { !screen.isShowingPaywall && screen.isKeyWindow }
        #expect(!screen.isShowingPaywall)
        #expect(harness.coordinator.paywall == nil)
        #expect(screen.isKeyWindow, "The app's own window should take input again")
    }

    enum SheetTiming: CaseIterable { case sheetClosesFirst, paywallOpensFirst }

    /// Signing in can bring Pro back before the paywall has finished opening.
    @Test(arguments: [0, 100, 250])
    func proArrivingAsThePaywallOpensClosesIt(milliseconds: Int) async throws {
        let screen = try TestScreen()
        defer { screen.tearDown() }
        let harness = PaywallHarness(presenter: PaywallPresenter())

        try screen.openPaywall(with: harness.coordinator)
        if milliseconds > 0 { try await Task.sleep(for: .milliseconds(milliseconds)) }
        harness.entitlements.update(isPro: true, source: "test")
        await screen.wait { !screen.isShowingPaywall && screen.isKeyWindow }

        #expect(!screen.isShowingPaywall)
        #expect(harness.coordinator.paywall == nil)
        #expect(screen.isKeyWindow, "The app's own window should take input again")
    }

    /// The gift is a second screen over the paywall. Neither may stay behind once it is bought.
    @Test func buyingTheGiftClosesBothScreens() async throws {
        let shownKey = "brickvalue_gift_offer_shown"
        UserDefaults.standard.removeObject(forKey: shownKey)
        defer { UserDefaults.standard.removeObject(forKey: shownKey) }
        let screen = try TestScreen()
        defer { screen.tearDown() }
        let harness = PaywallHarness(presenter: PaywallPresenter())
        harness.store.offer = .sampleWithGift
        harness.store.purchaseResult = .cancelled

        try screen.openPaywall(with: harness.coordinator)
        let paywall = try #require(harness.coordinator.paywall)
        await screen.wait { paywall.phase == .ready(.sampleWithGift) }
        await paywall.purchase()
        await screen.wait { screen.isShowingGift }
        #expect(screen.isShowingGift)

        harness.store.purchaseResult = .purchased
        await paywall.purchase()
        await screen.wait { !screen.isShowingPaywall && screen.isKeyWindow }

        #expect(harness.store.purchasedIDs.last == "gift")
        #expect(!screen.isShowingPaywall)
        #expect(harness.coordinator.paywall == nil)
        #expect(screen.isKeyWindow, "The app's own window should take input again")
    }

    @Test func superwallPromoActionStartsOfferCodeRedemption() async {
        let coordinator = AppSDKCoordinator(
            entitlementStore: EntitlementStore(defaults: testDefaults()),
            purchaseServicesEnabled: false
        )

        coordinator.handleCustomPaywallAction(withName: "showPromoRedeem")
        await Task.yield()

        #expect(coordinator.offerCodeRedemptionState == .presenting)
    }

    @Test func unknownSuperwallCustomActionDoesNothing() {
        let coordinator = AppSDKCoordinator(
            entitlementStore: EntitlementStore(defaults: testDefaults()),
            purchaseServicesEnabled: false
        )

        coordinator.handleCustomPaywallAction(withName: "not_a_promo_action")

        #expect(coordinator.offerCodeRedemptionState == .idle)
    }

    @Test func purchaseNotAllowedFailureUsesRecoveryMessage() {
        let failure = PurchaseFailure.from(
            revenueCatCode: 3,
            underlyingDomain: SKErrorDomain,
            underlyingCode: SKError.Code.paymentNotAllowed.rawValue,
            productID: "com.brickval.app.pro.yearly"
        )

        #expect(failure.category == .notAllowed)
        #expect(failure.errorDescription == BrickValLocalization.localized("Apple couldn't authorize this purchase on this device or account. Check your App Store or Screen Time purchase settings, then try again."))
        #expect(failure.errorDescription != "The device or user is not allowed to make the purchase.")
    }

    @Test func productionStoreKitTwoPurchaseNotAllowedTupleUsesRecoveryMessage() {
        let error = NSError(
            domain: "RevenueCat.ErrorCode",
            code: RevenueCat.ErrorCode.purchaseNotAllowedError.rawValue,
            userInfo: [
                "rc_code_name": "PURCHASE_NOT_ALLOWED",
                "rc_root_error": [
                    "domain": "StoreKit.Product.PurchaseError",
                    "code": 2,
                ],
            ]
        )

        let failure = PurchaseFailure.from(
            error: error,
            productID: "com.brickval.app.pro.yearly"
        )

        #expect(failure.category == .notAllowed)
        #expect(failure.revenueCatCode == RevenueCat.ErrorCode.purchaseNotAllowedError.rawValue)
        #expect(failure.underlyingDomain == "StoreKit.Product.PurchaseError")
        #expect(failure.underlyingCode == 2)
        #expect(failure.errorDescription == BrickValLocalization.localized("Apple couldn't authorize this purchase on this device or account. Check your App Store or Screen Time purchase settings, then try again."))
    }

    @Test func clientInvalidPurchaseFailureIsClassifiedAsConfiguration() {
        let failure = PurchaseFailure.from(
            revenueCatCode: 3,
            underlyingDomain: SKErrorDomain,
            underlyingCode: SKError.Code.clientInvalid.rawValue,
            productID: "com.brickval.app.pro.monthly"
        )

        #expect(failure.category == .configuration)
        #expect(failure.errorDescription == BrickValLocalization.localized("This subscription is temporarily unavailable. Please try again later."))
    }

    @Test func purchaseFailureCategoriesPreserveRetryGuidance() {
        let productUnavailable = PurchaseFailure.from(
            revenueCatCode: 5,
            underlyingDomain: nil,
            underlyingCode: nil,
            productID: "com.brickval.app.pro.monthly"
        )
        let network = PurchaseFailure.from(
            revenueCatCode: 10,
            underlyingDomain: nil,
            underlyingCode: nil,
            productID: "com.brickval.app.pro.yearly"
        )

        #expect(productUnavailable.category == .productUnavailable)
        #expect(productUnavailable.errorDescription == BrickValLocalization.localized("This subscription is temporarily unavailable. Please try again later."))
        #expect(network.category == .network)
        #expect(network.errorDescription == BrickValLocalization.localized("We couldn't connect to the App Store. Check your connection and try again."))
    }

    @Test func revenueCatPurchaseErrorPreservesStoreKitDiagnostics() {
        let error = NSError(
            domain: "RevenueCat.ErrorCode",
            code: 3,
            userInfo: [
                "rc_code_name": "PURCHASE_NOT_ALLOWED",
                "rc_root_error": [
                    "domain": SKErrorDomain,
                    "code": SKError.Code.paymentNotAllowed.rawValue,
                    "storeKitError": [
                        "skErrorCode": SKError.Code.paymentNotAllowed.rawValue,
                    ],
                ],
            ]
        )

        let failure = PurchaseFailure.from(
            error: error,
            productID: "com.brickval.app.pro.yearly"
        )

        #expect(failure.category == .notAllowed)
        #expect(failure.revenueCatCode == 3)
        #expect(failure.underlyingDomain == SKErrorDomain)
        #expect(failure.underlyingCode == SKError.Code.paymentNotAllowed.rawValue)
        #expect(failure.diagnosticProperties["product_id"] == "com.brickval.app.pro.yearly")
        #expect(failure.diagnosticProperties["revenuecat_error_code"] == "3")
        #expect(failure.diagnosticProperties["storekit_error_domain"] == SKErrorDomain)
        #expect(failure.diagnosticProperties["storekit_error_code"] == String(SKError.Code.paymentNotAllowed.rawValue))
    }

    @Test func cancellationAndPendingFailuresRemainNonAlertingOutcomes() {
        let cancelled = PurchaseFailure.from(
            revenueCatCode: 1,
            underlyingDomain: SKErrorDomain,
            underlyingCode: SKError.Code.paymentCancelled.rawValue,
            productID: "com.brickval.app.pro.monthly"
        )
        let pending = PurchaseFailure.from(
            revenueCatCode: 20,
            underlyingDomain: nil,
            underlyingCode: nil,
            productID: "com.brickval.app.pro.monthly"
        )

        #expect(cancelled.category == .cancelled)
        #expect(pending.category == .pending)
    }

    @Test func directStoreKitPaymentNotAllowedErrorIsNormalized() {
        let error = NSError(
            domain: SKErrorDomain,
            code: SKError.Code.paymentNotAllowed.rawValue,
            userInfo: [NSLocalizedDescriptionKey: "The device or user is not allowed to make the purchase."]
        )

        let failure = PurchaseFailure.from(
            error: error,
            productID: "com.brickval.app.pro.yearly"
        )

        #expect(failure.category == .notAllowed)
        #expect(failure.errorDescription == BrickValLocalization.localized("Apple couldn't authorize this purchase on this device or account. Check your App Store or Screen Time purchase settings, then try again."))
        #expect(failure.underlyingDomain == SKErrorDomain)
        #expect(failure.underlyingCode == SKError.Code.paymentNotAllowed.rawValue)
    }

    @Test func missingStoreKitProductUsesUnavailableMessage() {
        let failure = PurchaseFailure.from(
            error: PurchasingError.storeKitProductMissing,
            productID: "com.brickval.app.pro.monthly"
        )

        #expect(failure.category == .productUnavailable)
        #expect(failure.errorDescription == BrickValLocalization.localized("This subscription is temporarily unavailable. Please try again later."))
    }

    @Test func typedRevenueCatErrorsUseTheirStableCodes() {
        let notAllowed = PurchaseFailure.from(
            error: RevenueCat.ErrorCode.purchaseNotAllowedError,
            productID: "com.brickval.app.pro.yearly"
        )
        let pending = PurchaseFailure.from(
            error: RevenueCat.ErrorCode.paymentPendingError,
            productID: "com.brickval.app.pro.monthly"
        )

        #expect(notAllowed.category == .notAllowed)
        #expect(notAllowed.revenueCatCode == RevenueCat.ErrorCode.purchaseNotAllowedError.rawValue)
        #expect(pending.category == .pending)
        #expect(pending.revenueCatCode == RevenueCat.ErrorCode.paymentPendingError.rawValue)
    }

    @Test func storeKitTwoCancellationRemainsSilent() {
        let failure = PurchaseFailure.from(
            error: StoreKitError.userCancelled,
            productID: "com.brickval.app.pro.monthly"
        )

        #expect(failure.category == .cancelled)
    }

    @Test func directNetworkFailureUsesRetryMessage() {
        let failure = PurchaseFailure.from(
            error: URLError(.notConnectedToInternet),
            productID: "com.brickval.app.pro.yearly"
        )

        #expect(failure.category == .network)
        #expect(failure.errorDescription == BrickValLocalization.localized("We couldn't connect to the App Store. Check your connection and try again."))
    }

    private func testDefaults() -> UserDefaults {
        let suite = "PaywallRoutingTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }
}

@MainActor
private final class PaywallHarness {
    let presenter = FakePaywallPresenter()
    let store = FakePaywallStore()
    let entitlements = BrickVal.EntitlementStore(defaults: UserDefaults(suiteName: "PaywallHarness.\(UUID().uuidString)")!)
    let coordinator: AppSDKCoordinator

    init(presenter realPresenter: PaywallPresenter? = nil) {
        coordinator = AppSDKCoordinator(
            entitlementStore: entitlements,
            purchaseServicesEnabled: false,
            dismissPresentedPaywall: {},
            paywallStore: store,
            paywallPresenter: realPresenter ?? presenter
        )
    }
}

/// A real window, because UIKit decides when a screen appears during another's animation.
@MainActor
private final class TestScreen {
    let root = UIViewController()
    private let window: UIWindow
    private var paywallWindow: UIWindow?
    private let previousWindow: UIWindow?

    init() throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        previousWindow = scene.keyWindow
        window = UIWindow(windowScene: scene)
        window.rootViewController = root
        window.makeKeyAndVisible()
    }

    var isKeyWindow: Bool { window.isKeyWindow }

    var isShowingPaywall: Bool {
        guard let paywallWindow, !paywallWindow.isHidden else { return false }
        return paywallWindow.rootViewController?.presentedViewController != nil
    }

    var isShowingGift: Bool {
        isShowingPaywall && paywallWindow?.rootViewController?.presentedViewController?.presentedViewController != nil
    }

    /// Finds the new window at once, because the app under test may open a paywall of its own.
    func openPaywall(with coordinator: AppSDKCoordinator) throws {
        let scene = try #require(window.windowScene)
        let before = scene.windows
        coordinator.presentUpgrade(placement: .subscriptionUpgrade)
        paywallWindow = try #require(scene.windows.first { !before.contains($0) })
    }

    func showSheet() async {
        await withCheckedContinuation { continuation in
            root.present(UIViewController(), animated: false) { continuation.resume() }
        }
    }

    func wait(until condition: () -> Bool) async {
        for _ in 0..<100 where !condition() { try? await Task.sleep(for: .milliseconds(50)) }
    }

    func tearDown() {
        root.dismiss(animated: false)
        window.isHidden = true
        previousWindow?.makeKey()
    }
}

@MainActor
private final class FakePaywallPresenter: PaywallPresenting {
    var canPresent = true
    var holdsDismissal = false
    private(set) var presented: [PaywallModel] = []
    private(set) var isPresenting = false
    private var continuation: CheckedContinuation<Void, Never>?

    func present(_ model: PaywallModel) -> Bool {
        guard canPresent else { return false }
        presented.append(model)
        isPresenting = true
        return true
    }

    func dismiss() async {
        guard isPresenting else { return }
        if holdsDismissal {
            await withCheckedContinuation { continuation = $0 }
        }
        isPresenting = false
    }

    func finishDismissal() {
        continuation?.resume()
        continuation = nil
    }

    /// Lets the coordinator's follow-up work run after the paywall has gone.
    func waitForDismissal() async {
        for _ in 0..<20 { await Task.yield() }
    }
}
