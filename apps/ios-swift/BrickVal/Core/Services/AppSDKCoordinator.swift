import ClerkKit
import Foundation
import Observation
import RevenueCat
import Sentry
import StoreKit
import SuperwallKit

@Observable
@MainActor
final class AppSDKCoordinator: SuperwallDelegate {
    static func sentryFailedRequestTargets(for baseURL: URL) -> [String] {
        guard let host = baseURL.host, !host.isEmpty else { return [] }
        return [host]
    }

    let clerk: Clerk?
    let apiClient: BrickValAPIClient
    let analytics: PostHogAnalytics
    @ObservationIgnored let hangDiagnostics = AppHangDiagnostics()
    private(set) var purchasesConfigured = false
    private(set) var superwallConfigured = false
    private(set) var showsSubscriptionFallback = false
    private(set) var paywallPresentationError: String?
    private(set) var offerCodeRedemptionState: OfferCodeRedemptionState = .idle
    var purchaseRestrictionGuide: PurchaseRestrictionGuideContext?
    /// The built-in paywall while it is on screen.
    private(set) var paywall: PaywallModel?

    var superwallSeed: Int? {
        guard superwallConfigured else { return nil }
        if let seed = Superwall.shared.userAttributes["seed"] as? Int {
            return seed
        }
        if let seed = Superwall.shared.userAttributes["seed"] as? NSNumber {
            return seed.intValue
        }
        return nil
    }

    @ObservationIgnored private var purchaseController: RevenueCatPurchaseController?
    @ObservationIgnored private var offerCodeClient: (any OfferCodeRedemptionClient)?
    @ObservationIgnored private let entitlementStore: EntitlementStore
    @ObservationIgnored private let notificationCoordinator: NotificationCoordinator
    @ObservationIgnored private let dismissPresentedPaywall: @MainActor () async -> Void
    @ObservationIgnored private var pendingManualDismissal: (@MainActor () -> Void)?
    @ObservationIgnored private var pendingManualDismissalPlacement: ProPlacement?
    @ObservationIgnored private var paywallStore: (any PaywallStore)?
    @ObservationIgnored private let paywallPresenter: any PaywallPresenting
    @ObservationIgnored private let offerCodesEnabled: @MainActor () -> Bool

    init(
        entitlementStore: EntitlementStore,
        notificationCoordinator: NotificationCoordinator = NotificationCoordinator(),
        offerCodeClient: (any OfferCodeRedemptionClient)? = nil,
        purchaseServicesEnabled: Bool = true,
        dismissPresentedPaywall: @escaping @MainActor () async -> Void = {
            guard Superwall.isInitialized else { return }
            await Superwall.shared.dismiss()
        },
        paywallStore: (any PaywallStore)? = nil,
        paywallPresenter: (any PaywallPresenting)? = nil,
        offerCodesEnabled: @escaping @MainActor () -> Bool = { true }
    ) {
        self.entitlementStore = entitlementStore
        self.notificationCoordinator = notificationCoordinator
        self.offerCodeClient = offerCodeClient
        self.dismissPresentedPaywall = dismissPresentedPaywall
        self.paywallStore = paywallStore
        self.paywallPresenter = paywallPresenter ?? PaywallPresenter()
        self.offerCodesEnabled = offerCodesEnabled
        analytics = PostHogAnalytics(apiKey: Self.configurationValue("PostHogAPIKey"))
        entitlementStore.onProActivation = { [analytics] source, isTrial in
            var properties: [String: Any] = ["activation_source": source]
            properties["is_trial"] = isTrial
            analytics.capture(PostHogEvent.proAccessActivated, properties: properties)
        }
        let clerkKey = Self.configurationValue("ClerkPublishableKey")
        if let clerkKey {
            Clerk.configure(publishableKey: clerkKey)
            clerk = Clerk.shared
            apiClient = BrickValAPIClient.live(authToken: {
                try? await Clerk.shared.auth.getToken()
            })
        } else {
#if DEBUG
            clerk = .mockSignedOut
#else
            clerk = nil
#endif
            apiClient = .live()
        }

#if !DEBUG
        if let dsn = Self.configurationValue("SentryDSN") {
            SentrySDK.start { options in
                options.dsn = dsn
                let bundle = Bundle.main
                let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
                let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
                options.releaseName = "com.brickval.app@\(version)+\(build)"
                options.environment = "production"
                options.sendDefaultPii = false
                options.enableAutoSessionTracking = true
                options.failedRequestTargets = Self.sentryFailedRequestTargets(
                    for: APIConfiguration.live.baseURL
                )
            }
        }
#endif

        hangDiagnostics.record(.launch, .started)
        guard purchaseServicesEnabled else { return }

        let revenueCatKey = Self.configurationValue("RevenueCatAPIKey")
        let superwallKey = Self.configurationValue("SuperwallAPIKey")
        if let revenueCatKey {
            let controller = RevenueCatPurchaseController(
                entitlementStore: entitlementStore,
                notificationCoordinator: notificationCoordinator,
                recordAttempt: { [analytics] event, fields in
                    PurchaseAttempt.record(event: event, properties: fields, analytics: analytics)
                }
            )
            purchaseController = controller
            controller.onPurchaseRestriction = { [weak self] _, placement in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    await self.closePaywall(reason: .purchaseRestricted)
                    await self.dismissPresentedPaywall()
                    self.purchaseRestrictionGuide = PurchaseRestrictionGuideContext(placement: placement)
                }
            }
            if self.offerCodeClient == nil {
                self.offerCodeClient = controller
            }
            if self.paywallStore == nil {
                self.paywallStore = controller
            }
            Purchases.configure(withAPIKey: revenueCatKey)
            purchasesConfigured = true
            if let distinctID = analytics.distinctID {
                Purchases.shared.attribution.setAttributes(["$posthogUserId": distinctID])
            }
            if let superwallKey {
                Superwall.configure(apiKey: superwallKey, purchaseController: controller)
                // Superwall otherwise reads the device-wide locale list. Keep
                // its paywall language aligned with the app's effective
                // localization, including the user's in-app language choice.
                Superwall.shared.localeIdentifier = BrickValLocalization.effectiveLanguage.locale.identifier
                Superwall.shared.delegate = self
                superwallConfigured = true
            }
            entitlementStore.beginLoading()
            controller.startSyncing()
        }
    }

    func updateLocalization(_ language: BrickValLanguage) {
        guard superwallConfigured else { return }
        Superwall.shared.localeIdentifier = language.locale.identifier
    }

    func presentUpgrade() {
        _ = presentUpgrade(placement: .subscriptionUpgrade)
    }

    func retryAfterPurchaseRestriction(placement: String?) {
        guard AppStore.canMakePayments else { return }
        _ = presentUpgrade(placement: placement.flatMap(ProPlacement.init(rawValue:)) ?? .subscriptionUpgrade)
    }

    @discardableResult
    func presentUpgrade(
        placement: ProPlacement,
        params: [String: Any]? = nil,
        manualDismissal: (@MainActor () -> Void)? = nil
    ) -> Bool {
        let placement: ProPlacement = .onboardingHardAccess
        analytics.capture(
            PostHogEvent.upgradeRequested,
            properties: ["placement": placement.rawValue]
        )
        if let paywallStore, !usesRemotePaywall {
            showsSubscriptionFallback = false
            openPaywall(placement: placement, store: paywallStore, feature: nil, manualDismissal: manualDismissal)
            return true
        }
        guard superwallConfigured else {
            showsSubscriptionFallback = true
            return true
        }
        showsSubscriptionFallback = false
        paywallPresentationError = nil
        register(
            placement: placement,
            params: params,
            feature: nil,
            manualDismissal: manualDismissal
        )
        return true
    }

    @discardableResult
    func presentProFeature(
        placement: ProPlacement,
        params: [String: Any]? = nil,
        feature: @escaping @MainActor () -> Void
    ) -> Bool {
        analytics.capture(
            PostHogEvent.upgradeRequested,
            properties: [
                "placement": placement.rawValue,
                "source": "pro_feature",
            ]
        )
        if let paywallStore, !usesRemotePaywall {
            openPaywall(placement: placement, store: paywallStore, feature: feature, manualDismissal: nil)
            return true
        }
        guard superwallConfigured else {
            showsSubscriptionFallback = true
            return true
        }
        paywallPresentationError = nil
        resolveAndRegister(placement: placement, params: params, feature: feature)
        return true
    }

    /// Remote switch back to the Superwall paywall without an app release.
    private var usesRemotePaywall: Bool {
        superwallConfigured && analytics.isFeatureEnabled(Self.remotePaywallFlag)
    }

    private func openPaywall(
        placement: ProPlacement,
        store: any PaywallStore,
        feature: (@MainActor () -> Void)?,
        manualDismissal: (@MainActor () -> Void)?
    ) {
        guard paywall == nil else { return }
        paywallPresentationError = nil
        let model = PaywallModel(
            placement: placement,
            store: store,
            showsOfferCode: offerCodesEnabled(),
            isPro: { [entitlementStore] in entitlementStore.isPro },
            onClose: { [weak self] reason in
                Task { @MainActor [weak self] in
                    guard let self, await closePaywall(reason: reason) else { return }
                    if reason.grantsPro { feature?() }
                    if reason == .manualClose { manualDismissal?() }
                }
            },
            onRedeem: { [weak self] in
                self?.handleCustomPaywallAction(withName: Self.showPromoRedeemAction)
            }
        )
        guard paywallPresenter.present(model) else {
            handlePaywallPresentationFailure(placement: placement, reason: "not_presented")
            return
        }
        paywall = model
        purchaseController?.setPurchasePlacement(placement.rawValue)
        purchaseController?.setPaywall(name: PaywallModel.analyticsName, viewID: model.id)
        analytics.capture(
            PostHogEvent.paywallPresented,
            properties: [
                "placement": placement.rawValue,
                "source_placement": placement.rawValue,
                "paywall_view_id": model.id,
                "paywall": PaywallModel.analyticsName,
            ]
        )
    }

    /// Returns false when the built-in paywall was already closed.
    @discardableResult
    private func closePaywall(reason: PaywallModel.CloseReason) async -> Bool {
        guard let model = paywall else { return false }
        paywall = nil
        purchaseController?.setPurchasePlacement(nil)
        purchaseController?.clearPaywall()
        analytics.capture(
            PostHogEvent.paywallDismissed,
            properties: [
                "placement": model.placement.rawValue,
                "close_reason": reason.rawValue,
                "paywall_view_id": model.id,
                "paywall": PaywallModel.analyticsName,
            ]
        )
        await paywallPresenter.dismiss()
        return true
    }

    func dismissSubscriptionFallback() {
        showsSubscriptionFallback = false
    }

    func dismissPaywallPresentationError() {
        paywallPresentationError = nil
    }

    func isFeatureEnabled(_ key: String) -> Bool {
        analytics.isFeatureEnabled(key)
    }

    func reloadFeatureFlags() {
        analytics.reloadFeatureFlags()
    }

    func handleCustomPaywallAction(withName name: String) {
        guard name == Self.showPromoRedeemAction else { return }
        analytics.capture(
            PostHogEvent.offerCodeRedeemTapped,
            properties: ["action": name, "source": "paywall"]
        )
        requestOfferCodeRedemption()
    }

    var isOfferCodeRedemptionBusy: Bool {
        switch offerCodeRedemptionState {
        case .preparing, .presenting, .confirming:
            true
        case .idle, .failed:
            false
        }
    }

    func requestOfferCodeRedemption() {
        guard !isOfferCodeRedemptionBusy else { return }
        offerCodeRedemptionState = .preparing

        // A custom Superwall action leaves the paywall on screen. StoreKit's
        // redemption controller must be the only sheet in the presentation
        // stack, otherwise a later paywall purchase can appear over the code
        // form (or make the form look unresponsive). Wait for dismissal before
        // allowing the root view to present StoreKit.
        purchaseController?.setPurchasePlacement(nil)
        pendingManualDismissal = nil
        pendingManualDismissalPlacement = nil
        Task { @MainActor [weak self] in
            guard let self else { return }
            await closePaywall(reason: .offerCode)
            await dismissPresentedPaywall()
            guard offerCodeRedemptionState == .preparing else { return }
            offerCodeRedemptionState = .presenting
        }
    }

    func dismissOfferCodeRedemptionPresentation() {
        guard offerCodeRedemptionState == .preparing || offerCodeRedemptionState == .presenting else { return }
        offerCodeRedemptionState = .idle
    }

    func completeOfferCodeRedemption(_ result: Result<Void, Error>) async {
        switch result {
        case .success:
            await checkOfferCodeAccess()
        case .failure(let error):
            if case StoreKitError.userCancelled = error {
                offerCodeRedemptionState = .idle
            } else {
                offerCodeRedemptionState = .failed("We couldn't redeem that offer code. Please try again.")
            }
        }
    }

    func checkOfferCodeAccess() async {
        guard offerCodeRedemptionState != .confirming else { return }
        offerCodeRedemptionState = .confirming

        guard let offerCodeClient else {
            offerCodeRedemptionState = .failed("Offer codes aren't available in this build.")
            return
        }

        do {
            let isPro = try await offerCodeClient.syncPurchases()
            if isPro {
                entitlementStore.update(isPro: true, source: "offer_code")
                offerCodeRedemptionState = .idle
            } else {
                offerCodeRedemptionState = .failed("We couldn't confirm Pro access yet. Try checking again or restore purchases.")
            }
        } catch {
            offerCodeRedemptionState = .failed("We couldn't confirm Pro access yet. Try checking again or restore purchases.")
        }
    }

    func didDismissPaywall(withInfo paywallInfo: PaywallInfo) {
        let paywallName = purchaseController?.paywallName
        let paywallViewID = purchaseController?.paywallViewID
        purchaseController?.setPurchasePlacement(nil)
        purchaseController?.clearPaywall()
        var properties: [String: Any] = [
            "placement": String(describing: paywallInfo.presentedByPlacementWithName),
            "close_reason": String(describing: paywallInfo.closeReason),
        ]
        properties["paywall"] = paywallName
        properties["paywall_view_id"] = paywallViewID
        analytics.capture(
            PostHogEvent.paywallDismissed,
            properties: properties
        )
        guard let pendingManualDismissal,
              pendingManualDismissalPlacement?.rawValue == paywallInfo.presentedByPlacementWithName else {
            return
        }

        self.pendingManualDismissal = nil
        pendingManualDismissalPlacement = nil

        guard paywallInfo.closeReason == .manualClose else { return }
        pendingManualDismissal()
    }

    func setMonetizationCohort(_ cohort: MonetizationAccessCohort?) {
        analytics.setAccessCohort(cohort?.rawValue)
        notificationCoordinator.setAccessCohort(cohort?.rawValue)
        guard let cohort else { return }
        let attributes = [
            "access_cohort": cohort.rawValue,
            "access_experiment": "new_user_scan_gate_v1",
        ]
        if superwallConfigured {
            Superwall.shared.setUserAttributes(attributes)
        }
        if purchasesConfigured {
            Purchases.shared.attribution.setAttributes(attributes)
        }
    }

    @discardableResult
    func restorePurchases() async throws -> Bool {
        guard purchasesConfigured else { throw PurchasingError.storeKitProductMissing }
        let originalUser = clerk?.user?.id
        let originalCustomer = Purchases.shared.appUserID
        let info = try await Purchases.shared.restorePurchases()
        guard !Task.isCancelled, clerk?.user?.id == originalUser,
              Purchases.shared.appUserID == originalCustomer else { throw CancellationError() }
        let isPro = info.entitlements["pro"]?.isActive == true
        entitlementStore.update(isPro: isPro, source: "restore",
                                isTrial: info.entitlements["pro"].map { $0.periodType == .trial })
        if let purchaseController {
            purchaseController.startSyncing()
        }
        if superwallConfigured {
            let active = Set(info.entitlements.activeInCurrentEnvironment.keys.map { Entitlement(id: $0) })
            Superwall.shared.subscriptionStatus = active.isEmpty ? .inactive : .active(active)
        }
        return isPro
    }

    func synchronizeIdentity(userID: String?) async {
        notificationCoordinator.setSubscriberID(userID)
        if let userID {
            analytics.identify(userID: userID, isPro: entitlementStore.isPro)
        } else {
            analytics.reset()
        }
        guard purchasesConfigured else { return }
        if let userID {
            if Purchases.shared.appUserID != userID {
                // An account RevenueCat already knows doesn't inherit what was bought while signed out.
                let boughtSignedOut = Purchases.shared.isAnonymous && entitlementStore.isPro
                let login = try? await Purchases.shared.logIn(userID)
                guard !Task.isCancelled, clerk?.user?.id == userID else { return }
                if boughtSignedOut, let login, login.customerInfo.entitlements["pro"]?.isActive != true {
                    _ = try? await Purchases.shared.syncPurchases()
                }
            }
            guard !Task.isCancelled, clerk?.user?.id == userID else { return }
            await synchronizeServerEntitlement()
            guard !Task.isCancelled, clerk?.user?.id == userID else { return }
            if superwallConfigured { Superwall.shared.identify(userId: userID) }
        } else {
            if !Purchases.shared.isAnonymous {
                _ = try? await Purchases.shared.logOut()
            }
            guard !Task.isCancelled, clerk?.user == nil else { return }
            if superwallConfigured { Superwall.shared.reset() }
        }
        if let distinctID = analytics.distinctID {
            Purchases.shared.attribution.setAttributes(["$posthogUserId": distinctID])
        }
    }

    func synchronizeServerEntitlement() async {
        guard purchasesConfigured, let userID = clerk?.user?.id else { return }
        guard let result = try? await apiClient.syncSubscription(), !Task.isCancelled,
              clerk?.user?.id == userID, result.verified, result.isPro else {
            return
        }
        entitlementStore.update(isPro: true, source: "server_sync")
    }

    private func resolveAndRegister(
        placement: ProPlacement,
        params: [String: Any]?,
        feature: (@MainActor () -> Void)?,
        manualDismissal: (@MainActor () -> Void)? = nil
    ) {
        resolve(
            UpgradeRequest(
                placement: placement,
                params: params,
                feature: feature,
                manualDismissal: manualDismissal
            )
        )
    }

    private func resolve(_ request: UpgradeRequest) {
        Superwall.shared.getPresentationResult(
            forPlacement: request.placement.rawValue,
            params: request.params
        ) { @Sendable [weak self, request] result in
            self?.receive(result, for: request)
        }
    }

    private nonisolated func receive(_ result: PresentationResult, for request: UpgradeRequest) {
        Task { @MainActor [weak self, request] in
            self?.handle(result, for: request)
        }
    }

    private func handle(_ result: PresentationResult, for request: UpgradeRequest) {
        if case .paywall = result {
            register(
                placement: request.placement,
                params: request.params,
                feature: request.feature,
                manualDismissal: request.manualDismissal
            )
            return
        }

        if request.placement == .subscriptionUpgrade {
            register(
                placement: request.placement,
                params: request.params,
                feature: request.feature,
                manualDismissal: request.manualDismissal
            )
            return
        }

        var fallbackParams = request.params ?? [:]
        fallbackParams["source_placement"] = request.placement.rawValue
        register(
            placement: .subscriptionUpgrade,
            params: fallbackParams,
            feature: request.feature,
            manualDismissal: nil
        )
    }

    private func register(
        placement: ProPlacement,
        params: [String: Any]?,
        feature: (@MainActor () -> Void)?,
        manualDismissal: (@MainActor () -> Void)?
    ) {
        purchaseController?.setPurchasePlacement(placement.rawValue)
        pendingManualDismissal = manualDismissal
        pendingManualDismissalPlacement = manualDismissal == nil ? nil : placement

        let presentationHandler = PaywallPresentationHandler()
        presentationHandler.onPresent { [weak self] info in
            let paywallName = "superwall_\(info.name)"
            Task { @MainActor [weak self] in
                let paywallViewID = UUID().uuidString
                self?.purchaseController?.setPaywall(name: paywallName, viewID: paywallViewID)
                self?.analytics.capture(
                    PostHogEvent.paywallPresented,
                    properties: [
                        "placement": placement.rawValue,
                        "source_placement": (params?["source_placement"] as? String) ?? placement.rawValue,
                        "paywall": paywallName,
                        "paywall_view_id": paywallViewID,
                    ]
                )
                self?.showsSubscriptionFallback = false
                self?.paywallPresentationError = nil
            }
        }
        presentationHandler.onSkip { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handlePaywallPresentationFailure(placement: placement, reason: "skipped")
            }
        }
        presentationHandler.onError { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handlePaywallPresentationFailure(placement: placement, reason: "error")
            }
        }

        if let feature {
            Superwall.shared.register(
                placement: placement.rawValue,
                params: params,
                handler: presentationHandler
            ) {
                Task { @MainActor in feature() }
            }
        } else {
            Superwall.shared.register(
                placement: placement.rawValue,
                params: params,
                handler: presentationHandler
            )
        }
    }

    private func handlePaywallPresentationFailure(placement: ProPlacement, reason: String) {
        analytics.capture(
            PostHogEvent.paywallPresentationFailed,
            properties: [
                "placement": placement.rawValue,
                "reason": reason,
            ]
        )
        purchaseController?.setPurchasePlacement(nil)
        purchaseController?.clearPaywall()
        pendingManualDismissal = nil
        pendingManualDismissalPlacement = nil
        showsSubscriptionFallback = false
        paywallPresentationError = BrickValLocalization.localized("We couldn't load the upgrade options. Please try again.")
    }

    private static func configurationValue(_ key: String) -> String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed.contains("$(") ? nil : trimmed
    }

    private static let showPromoRedeemAction = "showPromoRedeem"
    private static let remotePaywallFlag = "superwall_paywall"
}

private struct UpgradeRequest: @unchecked Sendable {
    let placement: ProPlacement
    let params: [String: Any]?
    let feature: (@MainActor () -> Void)?
    let manualDismissal: (@MainActor () -> Void)?
}
