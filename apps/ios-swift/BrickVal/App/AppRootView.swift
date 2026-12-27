import SwiftUI

struct AppRootView: View {
    @Environment(AppRouter.self) private var router
    @Environment(CollectionStore.self) private var collectionStore
    @Environment(PreferencesStore.self) private var preferences
    @Environment(EntitlementStore.self) private var entitlements
    @Environment(MonetizationStore.self) private var monetization
    @Environment(\.appSDKCoordinator) private var coordinator
    @Environment(\.brickValAPIClient) private var api
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var migration = LegacyExpoMigration()
    @State private var isReady = false
    @State private var loadedCollection: ObjectIdentifier?
    @State private var isShowingLaunch = true
    @State private var migrationError: String?
    @State private var retryPurchasePlacement: String?
    @State private var didCaptureAppReady = false

    var body: some View {
        ZStack {
            if isReady {
                Group {
                    if isPurchaseFailureRootFixture {
                        Color.clear
                            .ignoresSafeArea()
                    } else if monetization.requiresUpdate {
                        UpdateRequiredView(
                            minimumBuild: monetization.minimumSupportedBuild,
                            updateURL: monetization.appUpdateURL ?? AppLinks.appStore
                        )
                    } else if preferences.hasCompletedOnboarding && !preferences.isReplayingOnboarding {
                        if loadedCollection != ObjectIdentifier(collectionStore) ||
                            collectionStore.ownerKey != (coordinator?.clerk?.user?.id).map(CollectionRepository.key) {
                            HardAccessStatusView()
                        } else if monetization.accessCohort == .hardTrial && entitlements.isLoading && !entitlements.isPro {
                            HardAccessStatusView()
                        } else if monetization.requiresProForApp(isPro: entitlements.isPro) ||
                                    (monetization.policy.requiresSubscription && coordinator?.clerk != nil && coordinator?.clerk?.user == nil) {
                            HardScanAccessView(onShowOnboarding: {
                                preferences.shouldReturnToOnboardingAccount = false
                                preferences.isReplayingOnboarding = true
                            })
                        } else if collectionStore.needsOwnershipChoice {
                            ownershipChoice
                        } else {
                            AppShellView()
                                .id(ObjectIdentifier(collectionStore))
                        }
                    } else {
                        OnboardingView(
                            entryPoint: preferences.shouldReturnToOnboardingAccount ? .account : .beginning
                        )
                    }
                }
            }

            if isShowingLaunch {
                BrickValLogoLoader(isHandingOff: false)
                    .transition(.opacity)
                    .allowsHitTesting(false)
                    .zIndex(1)
            }
        }
        // Fades onboarding in and out, however it starts or ends.
        .animation(
            reduceMotion ? .easeOut(duration: 0.2) : .timingCurve(0.22, 1, 0.36, 1, duration: 0.6),
            value: preferences.hasCompletedOnboarding && !preferences.isReplayingOnboarding
        )
        .task(id: ObjectIdentifier(collectionStore)) {
            await prepare()
        }
        .task(id: "\(entitlements.isPro)-\(entitlements.isLoading)") {
            guard entitlements.isPro,
                  !entitlements.isLoading,
                  monetization.shouldPresentExistingFreeUserExplainer
            else { return }
            monetization.markExistingFreeUserExplainerPresented()
        }
        .task(id: isReady) {
            guard isReady, isPurchaseFailureRootFixture else { return }
            try? await Task.sleep(for: .milliseconds(900))
            guard !Task.isCancelled else { return }
            coordinator?.purchaseRestrictionGuide = PurchaseRestrictionGuideContext(placement: nil)
        }
        .task(id: "\(scenePhase)-\(coordinator?.clerk?.user?.id ?? "signed-out")-\(preferences.referralOnboardingCompletionPending)") {
            guard !monetization.policy.requiresSubscription, scenePhase == .active,
                  preferences.referralOnboardingCompletionPending,
                  coordinator?.clerk?.user != nil
            else { return }
            guard preferences.referralCompletionUserID == nil ||
                    preferences.referralCompletionUserID == coordinator?.clerk?.user?.id else { return }
            preferences.referralCompletionUserID = coordinator?.clerk?.user?.id
            do {
                let response = try await api.completeReferralOnboarding()
                preferences.referralOnboardingCompletionPending = false
                monetization.applyReferralStatus(response.referral)
                coordinator?.analytics.capture(
                    PostHogEvent.referralOnboardingCompleted,
                    properties: ["qualified": response.qualified, "reward_granted": response.rewardGranted]
                )
            } catch {
                // Keep the flag set so a later app activation retries the acknowledgement.
            }
        }
        .alert("Data migration needs another try", isPresented: migrationErrorBinding) {
            Button("Retry") { Task { await migrate() } }
            Button("Not now", role: .cancel) { migrationError = nil }
        } message: {
            Text(migrationError ?? BrickValLocalization.localized("Your existing data has not been changed."))
        }
        .sheet(item: purchaseRestrictionGuideBinding, onDismiss: {
            guard let retryPurchasePlacement else { return }
            self.retryPurchasePlacement = nil
            coordinator?.retryAfterPurchaseRestriction(placement: retryPurchasePlacement)
        }) { guide in
            PurchaseRestrictionGuideView {
                retryPurchasePlacement = guide.placement ?? ""
            }
        }
    }

    private var ownershipChoice: some View {
        VStack(spacing: 20) {
            Image(systemName: "shippingbox")
                .font(.largeTitle)
                .accessibilityHidden(true)
            Text("Use the collection on this device?")
                .font(.title2.bold())
            Text("Only import it if it belongs to you. Starting empty leaves it available for another account.")
                .foregroundStyle(.secondary)
            if let error = collectionStore.errorMessage {
                Text(error).foregroundStyle(.red)
            }
            Button("Use this collection") {
                Task { await collectionStore.chooseOwnership(importExisting: true) }
            }
            .buttonStyle(.borderedProminent)
            Button("Start empty") {
                Task { await collectionStore.chooseOwnership(importExisting: false) }
            }
            .buttonStyle(.bordered)
        }
        .controlSize(.large)
        .multilineTextAlignment(.center)
        .padding(24)
        .disabled(collectionStore.isLoading)
    }

    private var migrationErrorBinding: Binding<Bool> {
        Binding(
            get: { migrationError != nil },
            set: { if !$0 { migrationError = nil } }
        )
    }

    private var purchaseRestrictionGuideBinding: Binding<PurchaseRestrictionGuideContext?> {
        Binding(
            get: { coordinator?.purchaseRestrictionGuide },
            set: { coordinator?.purchaseRestrictionGuide = $0 }
        )
    }

    private func prepare() async {
        if !isReady { await migrate() }
        guard !Task.isCancelled else { return }
        let signedOut = coordinator?.clerk != nil && collectionStore.ownerKey == nil
        await collectionStore.loadIfNeeded(cleanupOnly: signedOut && monetization.policy.requiresSubscription)
        guard !Task.isCancelled else { return }
        loadedCollection = ObjectIdentifier(collectionStore)
        isReady = true
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
            isShowingLaunch = false
        }
        guard !didCaptureAppReady else { return }
        didCaptureAppReady = true
        coordinator?.hangDiagnostics.record(.launch, .ready)
        coordinator?.analytics.capture(
            PostHogEvent.appReady,
            properties: [
                "launch_kind": launchAnalyticsKind,
                "has_completed_onboarding": preferences.hasCompletedOnboarding,
                "is_replay": preferences.isReplayingOnboarding,
            ]
        )
    }

    private var launchAnalyticsKind: String {
        if preferences.isReplayingOnboarding { return "onboarding_replay" }
        if preferences.hasCompletedOnboarding { return "returning" }
        return "first_run"
    }

    private var isPurchaseFailureRootFixture: Bool {
#if DEBUG
        ProcessInfo.processInfo.arguments.contains("-showPurchaseFailureRootDemo")
#else
        false
#endif
    }

    private func migrate() async {
        do {
            // Legacy data has no owner until its collector claims it.
            let unassigned = collectionStore.ownerKey == nil ? collectionStore : CollectionStore()
            _ = try await migration.run(collectionStore: unassigned, preferences: preferences)
            if isReady { await collectionStore.load() }
            monetization.protectExistingUserIfNeeded(
                hasCompletedOnboarding: preferences.hasCompletedOnboarding
            )
            coordinator?.setMonetizationCohort(monetization.accessCohort)
            migrationError = nil
        } catch {
            migrationError = BrickValLocalization.localized("Brickvalue could not copy your Expo data yet. Nothing was deleted.")
        }
    }
}

struct UpdateRequiredView: View {
    let minimumBuild: Int?
    let updateURL: URL

    var body: some View {
        VStack(spacing: 20) {
            Image("OnboardingLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 96, height: 96)
                .clipShape(.rect(cornerRadius: 22))

            VStack(spacing: 8) {
                Text("Update BrickValue")
                    .font(.title2.bold())
                Text(message)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Link(destination: updateURL) {
                Label("Update now", systemImage: "arrow.down.app.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 54)
            }
            .buttonStyle(.borderedProminent)
            .tint(AccentPreference.green.color)
            .accessibilityIdentifier("appUpdate.open")
        }
        .padding(24)
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(BrickValStyle.Primitive.brandInk.ignoresSafeArea())
        .foregroundStyle(.white)
        .preferredColorScheme(.dark)
    }

    private var message: String {
        if let minimumBuild {
            return BrickValLocalization.localized("This version is no longer supported. Install the latest update to keep scanning and valuing your collection. Build \(minimumBuild) or newer is required.")
        }
        return BrickValLocalization.localized("This version is no longer supported. Install the latest update to keep scanning and valuing your collection.")
    }
}

struct BrickValLogoLoader: View {
    let isHandingOff: Bool
    var showsBackground = true
    var showsWordmark = true
    var scale: CGFloat = 1

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasEntered = false
    @State private var haloExpanded = false
    @State private var wordmarkVisible = false

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if showsBackground {
                    BrickValStyle.Primitive.brandInk
                        .ignoresSafeArea()
                        .opacity(isHandingOff ? 0 : 1)
                        .animation(
                            .timingCurve(0.25, 1, 0.5, 1, duration: 0.44).delay(0.08),
                            value: isHandingOff
                        )
                }

                Circle()
                    .fill(BrickValStyle.Semantic.builderYellow.opacity(0.16))
                    .frame(width: 184 * scale, height: 184 * scale)
                    .scaleEffect(isHandingOff ? 4.8 : (haloExpanded ? 1.08 : 0.82))
                    .opacity(isHandingOff ? 0 : (haloExpanded ? 0.18 : 0.78))
                    .animation(
                        .timingCurve(0.16, 1, 0.3, 1, duration: 0.58),
                        value: isHandingOff
                    )
                    .accessibilityHidden(true)

                Image(systemName: "viewfinder")
                    .font(.system(size: 148 * scale, weight: .ultraLight))
                    .foregroundStyle(BrickValStyle.Primitive.white.opacity(0.42))
                    .scaleEffect(isHandingOff ? 3.25 : 0.92)
                    .opacity(isHandingOff ? 0 : (hasEntered ? 0.5 : 0))
                    .animation(
                        .timingCurve(0.16, 1, 0.3, 1, duration: 0.62),
                        value: isHandingOff
                    )
                    .accessibilityHidden(true)

                Image("OnboardingLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 132 * scale, height: 132 * scale)
                    .clipShape(RoundedRectangle(cornerRadius: 30 * scale, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 30 * scale, style: .continuous)
                            .stroke(BrickValStyle.Primitive.white.opacity(0.08), lineWidth: 1)
                    }
                    .shadow(
                        color: BrickValStyle.Primitive.black.opacity(isHandingOff ? 0 : 0.14),
                        radius: 24,
                        y: 12
                    )
                    .scaleEffect(isHandingOff ? 0.2 : (hasEntered ? 1 : 0.84))
                    .rotationEffect(.degrees(hasEntered ? 0 : -2))
                    .offset(y: isHandingOff ? proxy.size.height * 0.42 : 0)
                    .opacity(isHandingOff ? 0 : (hasEntered ? 1 : 0))
                    .animation(
                        .timingCurve(0.22, 1, 0.36, 1, duration: 0.56),
                        value: isHandingOff
                    )
                    .accessibilityLabel("BrickValue")

                if showsWordmark {
                    Text("BrickValue")
                        .font(.system(size: 27 * scale, weight: .bold, design: .rounded))
                        .tracking(-0.6)
                        .foregroundStyle(BrickValStyle.Primitive.white)
                        .offset(y: wordmarkVisible ? 100 * scale : 108 * scale)
                        .opacity(isHandingOff ? 0 : (wordmarkVisible ? 1 : 0))
                        .animation(
                            .timingCurve(0.22, 1, 0.36, 1, duration: 0.38),
                            value: wordmarkVisible
                        )
                        .animation(.easeOut(duration: 0.16), value: isHandingOff)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            guard !reduceMotion else {
                hasEntered = true
                haloExpanded = true
                wordmarkVisible = true
                return
            }

            withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.56)) {
                hasEntered = true
            }
            withAnimation(.easeInOut(duration: 1.15).repeatForever(autoreverses: true)) {
                haloExpanded = true
            }
            withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.38).delay(0.16)) {
                wordmarkVisible = true
            }
        }
    }
}
