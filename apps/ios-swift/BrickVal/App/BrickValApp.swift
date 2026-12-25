import SwiftUI

@main
struct BrickValApp: App {
    @UIApplicationDelegateAdaptor(BrickValAppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @State private var router = AppRouter()
    @State private var collectionStore = CollectionStore()
    @State private var preferences = PreferencesStore()
    @State private var entitlements = EntitlementStore()
    @State private var monetization: MonetizationStore
    @State private var currency = CurrencyStore()
    @State private var notifications: NotificationCoordinator
    @State private var sdkCoordinator: AppSDKCoordinator
    @State private var productFeedback: ProductFeedbackStore

    init() {
        let entitlementStore = EntitlementStore()
        let monetizationStore = MonetizationStore()
        let notificationCoordinator: NotificationCoordinator
#if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-showRetentionReminderDemo") {
            let demoDefaults = UserDefaults(suiteName: "BrickValRetentionDemo")!
            demoDefaults.removePersistentDomain(forName: "BrickValRetentionDemo")
            notificationCoordinator = NotificationCoordinator(defaults: demoDefaults,
                assignRetention: { ProcessInfo.processInfo.arguments.contains("-retentionHoldout") ? .holdout : .sequence })
        } else {
            notificationCoordinator = NotificationCoordinator()
        }
#else
        notificationCoordinator = NotificationCoordinator()
#endif
#if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-showProfileTabDemo") ||
            ProcessInfo.processInfo.arguments.contains("-showProGatingDemo") ||
            ProcessInfo.processInfo.arguments.contains("-showSettingsRootDemo") {
            entitlementStore.update(isPro: true)
        }
        // With -showHardAccessDemo, opens the paywall the way a finished onboarding scan does.
        monetizationStore.pendingScanPaywall = ProcessInfo.processInfo.arguments.contains("-openPaywall")
#endif
        let sdkCoordinator = AppSDKCoordinator(
            entitlementStore: entitlementStore,
            notificationCoordinator: notificationCoordinator,
            offerCodesEnabled: { monetizationStore.offerCodesEnabled }
        )
        notificationCoordinator.eventHandler = { [weak sdkCoordinator] event, properties in
            sdkCoordinator?.analytics.capture(event, properties: properties)
        }
        _entitlements = State(initialValue: entitlementStore)
        _monetization = State(initialValue: monetizationStore)
        _notifications = State(initialValue: notificationCoordinator)
        _sdkCoordinator = State(initialValue: sdkCoordinator)
        _productFeedback = State(initialValue: ProductFeedbackStore(api: sdkCoordinator.apiClient))
    }

    var body: some Scene {
        WindowGroup {
            let language = preferences.effectiveLanguage
            SDKEnvironmentRootView(coordinator: sdkCoordinator)
                .environment(router)
                .environment(collectionStore)
                .environment(preferences)
                .environment(entitlements)
                .environment(monetization)
                .environment(currency)
                .environment(notifications)
                .environment(productFeedback)
                .environment(\.locale, language.locale)
                .environment(
                    \.layoutDirection,
                    language.isRightToLeft ? .rightToLeft : .leftToRight
                )
                .environment(\.appSDKCoordinator, sdkCoordinator)
                .environment(\.brickValAPIClient, sdkCoordinator.apiClient)
                .preferredColorScheme(activeColorScheme)
                .environment(\.brickValAccent, activeAccent)
                .tint(activeAccent)
                .onOpenURL(perform: router.handle)
                .onAppear {
                    notifications.updatePolicy(monetization.policy.notifications)
                    notifications.updateLanguage(language)
                    sdkCoordinator.updateLocalization(language)
                    appDelegate.onDeviceToken = { token in
                        notifications.setAPNsDeviceToken(token)
                    }
                    notifications.setDeviceRegistrationHandler { registration in
                        try await sdkCoordinator.apiClient.registerNotificationDevice(registration)
                    }
                    notifications.setResponseHandler { url in
                        router.handleNotification(url: url, onboardingCompleted: preferences.hasCompletedOnboarding)
                    }
                }
                .onChange(of: monetization.policy) { _, policy in
                    notifications.updatePolicy(policy.notifications)
                }
                .onChange(of: preferences.hasCompletedOnboarding, initial: true) { _, completed in
                    notifications.updateOnboardingStatus(completed)
                    if completed { router.completeNotificationOnboarding() }
                }
                .onChange(of: preferences.languageOverride) { _, _ in
                    let language = preferences.effectiveLanguage
                    notifications.updateLanguage(language)
                    sdkCoordinator.updateLocalization(language)
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { Task { await notifications.refreshAuthorizationStatus() } }
                }
                .onChange(of: sdkCoordinator.clerk?.user?.id, initial: true) { previous, userID in
                    guard collectionStore.ownerKey != userID.map(CollectionRepository.key) else { return }
                    router.collectionPath.removeAll()
                    router.scanPath.removeAll()
                    router.settingsPath.removeAll()
                    if previous != nil { router.selectedTab = .scan }
                    collectionStore = CollectionStore(repository: CollectionRepository(accountID: userID))
                }
                .onChange(of: collectionStore.items.isEmpty) { _, empty in
                    notifications.updateCollectionPresence(!empty)
                }
                .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name.NSSystemTimeZoneDidChange)) { _ in
                    Task { await notifications.refreshAuthorizationStatus() }
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                    Task { await notifications.refreshAuthorizationStatus() }
                }
                .task {
                    notifications.updateCollectionPresence(!collectionStore.items.isEmpty)
                    await notifications.refreshAuthorizationStatus()
                    await currency.refresh(using: sdkCoordinator.apiClient)
                }
        }
    }

    private var activeAccent: Color {
        entitlements.isPro ? preferences.accent.color : AccentPreference.green.color
    }

    private var activeColorScheme: ColorScheme? {
        if !preferences.hasCompletedOnboarding ||
            preferences.isReplayingOnboarding ||
            ProcessInfo.processInfo.arguments.contains("-showOnboardingDemo") ||
            ProcessInfo.processInfo.arguments.contains("-showOnboardingAccountDemo") ||
            ProcessInfo.processInfo.arguments.contains("-showOnboardingDetailsDemo") {
            return preferences.isShowingDarkOnboarding ? .dark : .light
        }
        return entitlements.isPro ? preferences.theme.colorScheme : ThemePreference.dark.colorScheme
    }
}

final class BrickValAppDelegate: NSObject, UIApplicationDelegate {
    var onDeviceToken: (@MainActor @Sendable (String) -> Void)?

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        let token = deviceToken.map { String(format: "%02x", $0) }.joined()
        Task { @MainActor [weak self] in
            self?.onDeviceToken?(token)
        }
    }
}
