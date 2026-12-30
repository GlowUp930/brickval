import ClerkKit
import SwiftUI

struct HardAccessStatusView: View {
    var body: some View {
        ZStack {
            BrickValStyle.Primitive.black.ignoresSafeArea()

            VStack(spacing: BrickValStyle.Primitive.space16) {
                ProgressView()
                    .tint(.white)
                    .controlSize(.large)
                Text("Checking your access...")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.72))
            }
        }
        .preferredColorScheme(.dark)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Checking your BrickValue Pro access")
    }
}

struct HardScanAccessView: View {
    @Environment(MonetizationStore.self) private var monetization
    @Environment(EntitlementStore.self) private var entitlements
    @Environment(\.appSDKCoordinator) private var coordinator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showAccount = false
    @State private var contentVisible = false
    // Closing the paywall makes this screen appear again, which must not reopen it.
    @State private var hasOpenedPaywall = false
    var onShowOnboarding: (() -> Void)? = nil

    var body: some View {
        ZStack {
            if shouldShowExistingFreeExplainer {
                BrickValStyle.Primitive.black.ignoresSafeArea()
            } else {
                PaywallBackdrop().ignoresSafeArea()
            }

            GeometryReader { proxy in
                let isCompact = proxy.size.height < 820
                let isShowingExistingFreeExplainer = shouldShowExistingFreeExplainer
                let topPadding = isCompact ? BrickValStyle.Primitive.space8 : BrickValStyle.Primitive.space24
                let bottomPadding = BrickValStyle.Primitive.space24

                ScrollView {
                    VStack(spacing: 0) {
                        if isShowingExistingFreeExplainer {
                            existingFreeExplainer(isCompact: isCompact)
                        } else {
                            hardAccessContent(isCompact: isCompact)
                        }
                    }
                    .frame(maxWidth: 520)
                    .frame(minHeight: max(0, proxy.size.height - topPadding - bottomPadding))
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, BrickValStyle.Primitive.space24)
                    .padding(.top, topPadding)
                    .padding(.bottom, bottomPadding)
                    .opacity(contentVisible ? 1 : 0)
                    .offset(y: reduceMotion || contentVisible ? 0 : 16)
                }
                .scrollIndicators(.hidden)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .preferredColorScheme(.dark)
        .sheet(isPresented: subscriptionFallbackBinding) {
            NavigationStack {
                SubscriptionView()
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Done") { coordinator?.dismissSubscriptionFallback() }
                        }
                }
            }
        }
        .sheet(isPresented: $showAccount) {
            NavigationStack { AccountView() }
        }
        .onChange(of: coordinator?.clerk?.user?.id) { _, userID in
            if userID != nil { showAccount = false }
        }
        .alert("Upgrade unavailable", isPresented: paywallErrorBinding) {
            Button("OK", role: .cancel) {
                coordinator?.dismissPaywallPresentationError()
            }
        } message: {
            Text(coordinator?.paywallPresentationError ?? BrickValLocalization.localized("Something went wrong. Please try again in a moment."))
        }
        .onAppear { coordinator?.hangDiagnostics.record(.accessGate, .appeared) }
        .onDisappear { coordinator?.hangDiagnostics.record(.accessGate, .disappeared) }
        .task {
            let source = monetization.pendingScanPaywall ? "onboarding_personal_scan" : "access_gate"
            monetization.pendingScanPaywall = false
            if !hasOpenedPaywall && !entitlements.isPro && !shouldShowExistingFreeExplainer {
                // The offer rises over a plain background; this screen fills in behind it.
                presentPaywall(source: source)
                try? await Task.sleep(for: .milliseconds(700))
            }
            reveal()
        }
    }

    private var shouldShowExistingFreeExplainer: Bool {
        monetization.shouldPresentExistingFreeUserExplainer && !entitlements.isPro
    }

    /// What stays on screen after the paywall is closed.
    private func hardAccessContent(isCompact: Bool) -> some View {
        VStack(spacing: isCompact ? BrickValStyle.Primitive.space12 : BrickValStyle.Primitive.space16) {
            PaywallSlabStage()
                .frame(height: isCompact ? 280 : 360)
            Text(entitlements.isPro ? "BrickValue Pro is active" : "Know the rare one, without guessing")
                .font(.system(isCompact ? .title : .largeTitle, weight: .heavy))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            actions
        }
        .foregroundStyle(PaywallStyle.text)
    }

    private func existingFreeExplainer(isCompact: Bool) -> some View {
        VStack(spacing: isCompact ? BrickValStyle.Primitive.space16 : BrickValStyle.Primitive.space24) {
            Spacer(minLength: BrickValStyle.Primitive.space16)

            Capsule()
                .fill(Color(red: 0.72, green: 0.61, blue: 0.39))
                .frame(width: 32, height: 3)
                .accessibilityHidden(true)

            Text("A new chapter for BrickValue")
                .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            Text("We’re a small independent team. To keep building BrickValue, we’re moving to Pro access.")
                .font(.body)
                .lineSpacing(4)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)

            Text("Your collection is still saved on this device.")
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(Color(red: 0.76, green: 0.87, blue: 0.79))
                .fixedSize(horizontal: false, vertical: true)

            Text("Subscribe to view your saved items and continue scanning.")
                .font(.body)
                .lineSpacing(4)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)

            Button(action: viewProOptions) {
                Text("View Pro options")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(Color(red: 0.09, green: 0.12, blue: 0.10))
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(
                        Color(red: 0.78, green: 0.88, blue: 0.81),
                        in: Capsule()
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("hardAccess.existingFree.viewProOptions")

            existingFreeLinks

            Spacer(minLength: BrickValStyle.Primitive.space16)
        }
        .padding(.vertical, BrickValStyle.Primitive.space16)
    }

    private var existingFreeLinks: some View {
        VStack(spacing: 0) {
            PurchaseRestoreButton()
            .frame(maxWidth: .infinity, minHeight: 44)
            .accessibilityIdentifier("hardAccess.existingFree.restore")

            if monetization.offerCodesEnabled {
                Button("Redeem offer code") {
                    coordinator?.requestOfferCodeRedemption()
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .disabled(coordinator?.isOfferCodeRedemptionBusy == true)
                .accessibilityIdentifier("hardAccess.existingFree.offerCode")

                OfferCodeRedemptionStatusView(
                    state: coordinator?.offerCodeRedemptionState ?? .idle,
                    alignment: .center,
                    onCheckAccess: { Task { await coordinator?.checkOfferCodeAccess() } }
                )
                .foregroundStyle(.white)
                .tint(.white)
            }

            if coordinator?.clerk?.user != nil {
                Button("Manage Account") { presentAccount() }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityIdentifier("hardAccess.existingFree.manageAccount")
            }
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(.white.opacity(0.76))
        .buttonStyle(.plain)
    }

    private func presentAccount() {
        coordinator?.hangDiagnostics.request(
            .account, from: .accessGate, includesAuthentication: coordinator?.clerk?.user == nil
        )
        showAccount = true
    }

    private func viewProOptions() {
        monetization.markExistingFreeUserExplainerPresented()
        presentPaywall(source: "existing_free_access_explainer")
    }

    private var actions: some View {
        VStack(spacing: 0) {
            Button {
                if entitlements.isPro { presentAccount() } else { presentPaywall(source: "scanner_gate") }
            } label: {
                Text(entitlements.isPro ? "Sign in to continue" : "View Pro options")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(PaywallStyle.ink)
                    .frame(maxWidth: .infinity, minHeight: 58)
            }
            .buttonStyle(PaywallButtonStyle())
            .accessibilityIdentifier("hardAccess.viewProOptions")
            .padding(.bottom, BrickValStyle.Primitive.space8)

            if coordinator?.clerk?.user != nil {
                Button("Manage Account") { presentAccount() }
                    .frame(maxWidth: .infinity, minHeight: 44)
            } else if !entitlements.isPro {
                Button { presentAccount() } label: {
                    ViewThatFits {
                        HStack(spacing: 4) { signInWords }
                        VStack(spacing: 2) { signInWords }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("hardAccess.signIn")
            }

            PurchaseRestoreButton()
                .frame(maxWidth: .infinity, minHeight: 44)

            if monetization.offerCodesEnabled {
                Button("Redeem offer code") { coordinator?.requestOfferCodeRedemption() }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .disabled(coordinator?.isOfferCodeRedemptionBusy == true)

                OfferCodeRedemptionStatusView(
                    state: coordinator?.offerCodeRedemptionState ?? .idle,
                    alignment: .center,
                    onCheckAccess: { Task { await coordinator?.checkOfferCodeAccess() } }
                )
                .foregroundStyle(PaywallStyle.text)
                .tint(PaywallStyle.text)
            }

            if let onShowOnboarding {
                Button("Replay app tour", action: onShowOnboarding)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityIdentifier("hardAccess.showOnboarding")
            }
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(PaywallStyle.secondaryText)
    }

    @ViewBuilder private var signInWords: some View {
        Text("Already have an account?")
        Text("Sign In").foregroundStyle(PaywallStyle.text).underline()
    }

    private func presentPaywall(source: String) {
        hasOpenedPaywall = true
        coordinator?.presentUpgrade(
            placement: .onboardingHardAccess,
            params: [
                "cohort": monetization.accessCohort?.rawValue ?? "unknown",
                "source": source,
                "trial_days": monetization.trialDays,
            ],
        )
    }

    private var subscriptionFallbackBinding: Binding<Bool> {
        Binding(
            get: { coordinator?.showsSubscriptionFallback == true },
            set: { if !$0 { coordinator?.dismissSubscriptionFallback() } }
        )
    }

    private var paywallErrorBinding: Binding<Bool> {
        Binding(
            get: { coordinator?.paywallPresentationError != nil },
            set: { if !$0 { coordinator?.dismissPaywallPresentationError() } }
        )
    }

    private func reveal() {
        withAnimation(reduceMotion ? nil : .timingCurve(0.22, 1, 0.36, 1, duration: 0.45)) {
            contentVisible = true
        }
    }
}

#Preview {
    NavigationStack { HardScanAccessView() }
        .environment(MonetizationStore(experimentRoll: { 0 }))
        .environment(EntitlementStore())
}

struct PurchaseRestoreButton: View {
    @Environment(EntitlementStore.self) private var entitlements
    @Environment(\.appSDKCoordinator) private var coordinator
    @State private var restoring = false
    @State private var restoreMessage: String?

    var body: some View {
        VStack(spacing: 4) {
            Button {
                guard !restoring else { return }
                restoring = true
                restoreMessage = nil
                Task {
                    defer { restoring = false }
                    do {
                        guard let coordinator else { throw PurchasingError.storeKitProductMissing }
                        let restored = try await coordinator.restorePurchases()
                        if restored {
                            restoreMessage = coordinator.clerk?.user == nil
                                ? BrickValLocalization.localized("Pro restored. Sign in to continue.")
                                : BrickValLocalization.localized("Purchases restored.")
                        } else {
                            restoreMessage = BrickValLocalization.localized("No active subscription found.")
                        }
                    } catch is CancellationError {
                        return
                    } catch {
                        restoreMessage = BrickValLocalization.localized("We couldn't connect to the App Store. Check your connection and try again.")
                    }
                }
            } label: {
                if restoring {
                    ProgressView("Restoring purchases…")
                } else {
                    Text("Restore purchases").frame(minHeight: 44)
                }
            }
            .disabled(restoring)
            if let notice = restoreMessage ?? entitlements.errorMessage {
                Text(verbatim: notice)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
    }
}
