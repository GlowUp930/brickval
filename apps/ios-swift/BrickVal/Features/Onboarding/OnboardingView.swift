import AVFoundation
import AuthenticationServices
import ClerkKit
import PhotosUI
import PostHog
import SwiftUI
import UIKit

enum OnboardingEntryPoint {
    case beginning
    case account
}

struct OnboardingView: View {
    @Environment(NotificationCoordinator.self) private var notifications
    @Environment(PreferencesStore.self) private var preferences
    @Environment(MonetizationStore.self) private var monetization
    @Environment(\.appSDKCoordinator) private var coordinator
    @Environment(\.brickValAPIClient) private var api
    @Environment(AppRouter.self) private var router
    @Namespace private var scanTransition
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step: OnboardingStep = .video
    @State private var presentedSheet: OnboardingSheet?
    @State private var authenticatingProvider: OnboardingAuthProvider?
    @State private var alertMessage: String?
    @State private var didCaptureAnalytics = false
    @State private var onboardingSessionID = UUID().uuidString
    @State private var referralCode = ""
    @State private var referralMessage: String?
    @State private var isClaimingReferral = false
    @State private var didFinishOnboarding = false
    private let onFinish: () -> Void

    init(
        entryPoint: OnboardingEntryPoint = .beginning,
        onFinish: @escaping () -> Void = {}
    ) {
        self.onFinish = onFinish
        _step = State(initialValue: entryPoint == .account ? .account : .video)
#if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-showOnboardingAccountDemo") {
            _step = State(initialValue: .account)
        } else if ProcessInfo.processInfo.arguments.contains("-showOnboardingDetailsDemo") {
            _step = State(initialValue: .value)
        }
#endif
    }

    var body: some View {
        ZStack {
            Color.white
                .ignoresSafeArea()

            if step == .personalScan {
                PersonalScanPreview(transitionID: scanTransition, skip: finishOnboarding) {
                    monetization.pendingScanPaywall = true
                    finishOnboarding()
                }
                .transition(.opacity)
            } else if step == .lot {
                OnboardingLotDemo(transitionID: scanTransition, finish: {
                    withAnimation(reduceMotion ? .linear(duration: 0.16) : .timingCurve(0.22, 1, 0.36, 1, duration: 0.5)) {
                        step = .personalScan
                    }
                }) { action in
                    var properties = stepAnalyticsProperties(for: .lot)
                    properties["action"] = action
                    coordinator?.analytics.capture("onboarding_lot_demo", properties: properties)
                }
                .transition(.opacity)
            } else {
                OnboardingDemoScreen(
                    playsVideo: step == .video,
                    getStarted: start,
                    signIn: presentSignIn
                )
                .postHogNoMask()
                .opacity(step == .video ? 1 : 0)
                .scaleEffect(reduceMotion || step == .video ? 1 : 0.985)
                .allowsHitTesting(step == .video)
                .accessibilityHidden(step != .video)

                if step.isDetailStep {
                    OnboardingDetailSequence(step: step, advance: advanceDetailStep)
                        .postHogNoMask()
                }

                OnboardingAccountScreen(
                    authenticatingProvider: authenticatingProvider,
                    back: showIntroduction,
                    signInWithApple: { authenticate(with: .apple) },
                    signInWithGoogle: { authenticate(with: .google) },
                    skip: continueFromAccount
                )
                .postHogNoMask()
                .opacity(step == .account ? 1 : 0)
                .scaleEffect(reduceMotion || step == .account ? 1 : 0.985)
                .allowsHitTesting(step == .account)
                .accessibilityHidden(step != .account)

                OnboardingReferralScreen(
                    code: $referralCode,
                    message: referralMessage,
                    isClaiming: isClaimingReferral,
                    isSignedIn: coordinator?.clerk?.user != nil,
                    isPreview: false,
                    back: showAccountStep,
                    apply: applyReferralCode,
                    signIn: presentSignIn,
                    skip: finishOnboarding
                )
                .opacity(step == .referral ? 1 : 0)
                .scaleEffect(reduceMotion || step == .referral ? 1 : 0.985)
                .allowsHitTesting(step == .referral)
                .accessibilityHidden(step != .referral)
            }
        }
        .preferredColorScheme(.light)
        .interactiveDismissDisabled()
        .onAppear {
            guard !didCaptureAnalytics else { return }
            didCaptureAnalytics = true
            let properties: [String: Any] = [
                "launch_kind": onboardingLaunchKind,
                "is_replay": preferences.isReplayingOnboarding,
                "entry_point": step == .account ? "account" : "video",
                "onboarding_session_id": onboardingSessionID,
            ]
            coordinator?.analytics.capture(
                PostHogEvent.onboardingScreenShown,
                properties: properties
            )
            coordinator?.analytics.capture(
                PostHogEvent.onboardingStepShown,
                properties: stepAnalyticsProperties(for: step)
            )
        }
        .onAppear { coordinator?.hangDiagnostics.record(.onboarding, .appeared) }
        .onDisappear { coordinator?.hangDiagnostics.record(.onboarding, .disappeared) }
        .sheet(item: $presentedSheet) { sheet in
            switch sheet {
            case .auth:
                if let clerk = coordinator?.clerk {
                    BrickValueAuthView(isDismissible: true)
                        .environment(clerk)
                }
            }
        }
        .onChange(of: presentedSheet) { previous, current in
            guard previous == .auth, current == nil, coordinator?.clerk?.user != nil else { return }
            if step == .referral, referralCode.count == 8 {
                Task { await claimReferralCode() }
            } else {
                continueFromAccount()
            }
        }
        .onChange(of: router.pendingReferralCode) { _, newCode in
            guard let newCode, step == .referral else { return }
            referralCode = newCode
        }
        .onChange(of: step) { _, newStep in
            coordinator?.analytics.capture(
                PostHogEvent.onboardingStepShown,
                properties: stepAnalyticsProperties(for: newStep)
            )
        }
        .task(id: step) {
            guard step == .referral else { return }
            if let pendingReferralCode = router.pendingReferralCode {
                referralCode = pendingReferralCode
            }
        }
        .alert("Couldn’t sign in", isPresented: alertBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(alertMessage ?? BrickValLocalization.localized("You can continue without an account and sign in later from Profile."))
        }
    }

    private var alertBinding: Binding<Bool> {
        Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )
    }

    private func presentSignIn() {
        guard coordinator?.clerk != nil else {
            alertMessage = BrickValLocalization.localized("Sign-in is unavailable in this build. You can continue and sign in later from Profile.")
            return
        }
        coordinator?.hangDiagnostics.request(.authentication, from: .onboarding)
        presentedSheet = .auth
    }

    private func start() {
        coordinator?.analytics.capture(
            PostHogEvent.onboardingGetStartedTapped,
            properties: [
                "from_step": "video",
                "launch_kind": onboardingLaunchKind,
                "is_replay": preferences.isReplayingOnboarding,
                "onboarding_session_id": onboardingSessionID,
            ]
        )
        // On first use the Pro screen already offers sign-in, restore and plans.
        // Keep the more detailed tour available from Replay app tour.
        if !preferences.isReplayingOnboarding {
            if monetization.policy.requiresSubscription { step = .lot }
            else { showAccountStep() }
            return
        }
        withAnimation(reduceMotion ? nil : .timingCurve(0.22, 1, 0.36, 1, duration: 0.42)) {
            step = .value
        }
    }

    private func stepAnalyticsProperties(for step: OnboardingStep) -> [String: Any] {
        [
            "step": step.analyticsName,
            "step_index": step.progressIndex ?? -1,
            "launch_kind": onboardingLaunchKind,
            "is_replay": preferences.isReplayingOnboarding,
            "onboarding_session_id": onboardingSessionID,
        ]
    }

    private func showIntroduction() {
        withAnimation(reduceMotion ? nil : .timingCurve(0.22, 1, 0.36, 1, duration: 0.38)) {
            step = .video
        }
    }

    private func showAccountStep() {
        withAnimation(reduceMotion ? nil : .timingCurve(0.22, 1, 0.36, 1, duration: 0.38)) {
            step = .account
        }
    }

    private func continueFromAccount() {
        guard !monetization.policy.requiresSubscription, !preferences.isReplayingOnboarding else {
            finishOnboarding()
            return
        }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.28)) {
            step = .referral
        }
    }

    private func advanceDetailStep() {
        if step == .trust {
            finishOnboarding()
            return
        }
        let nextStep: OnboardingStep? = switch step {
        case .value: .scanReveal
        case .scanReveal: .trust
        default: nil
        }
        guard let nextStep else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.28)) {
            step = nextStep
        }
    }

    private func authenticate(with provider: OnboardingAuthProvider) {
        guard let clerk = coordinator?.clerk else {
            alertMessage = BrickValLocalization.localized("Sign-in is unavailable in this build. You can continue and sign in later from Profile.")
            return
        }

        authenticatingProvider = provider
        Task {
            do {
                switch provider {
                case .apple:
                    _ = try await clerk.auth.signInWithApple()
                case .google:
                    _ = try await clerk.auth.signInWithOAuth(provider: .google)
                }
                authenticatingProvider = nil
                if clerk.user != nil {
                    coordinator?.analytics.capture(
                        PostHogEvent.signInCompleted,
                        properties: ["provider": provider.rawValue]
                    )
                    continueFromAccount()
                } else {
                    coordinator?.hangDiagnostics.request(.authentication, from: .onboarding)
                    presentedSheet = .auth
                }
            } catch {
                authenticatingProvider = nil
                guard !isAuthenticationCancellation(error) else { return }
                alertMessage = BrickValLocalization.localized("Sign-in didn’t complete. Check your connection and try again.")
            }
        }
    }

    private func isAuthenticationCancellation(_ error: Error) -> Bool {
        if let error = error as? ASAuthorizationError {
            return error.code == .canceled
        }
        if let error = error as? ASWebAuthenticationSessionError {
            return error.code == .canceledLogin
        }
        return false
    }

    private func finishOnboarding() {
        guard !didFinishOnboarding else { return }
        didFinishOnboarding = true

        let isReplay = preferences.isReplayingOnboarding
        let launchKind = isReplay ? "onboarding_replay" : "first_run"
        preferences.isReplayingOnboarding = false
        preferences.shouldReturnToOnboardingAccount = false
        preferences.hasCompletedOnboarding = true
        router.completeNotificationOnboarding()
        if !isReplay {
            monetization.enrollNewUserIfNeeded(seed: coordinator?.superwallSeed)
        }
        coordinator?.setMonetizationCohort(monetization.accessCohort)
        coordinator?.analytics.capture(
            PostHogEvent.onboardingCompleted,
            properties: [
                "signed_in": coordinator?.clerk?.user != nil,
                "launch_kind": launchKind,
                "is_replay": isReplay,
                "completion_path": coordinator?.clerk?.user != nil ? "signed_in" : "guest",
                "onboarding_session_id": onboardingSessionID,
            ]
        )
        if !monetization.policy.requiresSubscription, !isReplay, coordinator?.clerk?.user != nil {
            preferences.referralCompletionUserID = coordinator?.clerk?.user?.id
            preferences.referralOnboardingCompletionPending = true
            Task { await completeReferralOnboardingIfPossible() }
        }
        onFinish()
    }

    private var onboardingLaunchKind: String {
        if preferences.isReplayingOnboarding { return "onboarding_replay" }
        if preferences.hasCompletedOnboarding { return "returning" }
        return "first_run"
    }

    private func applyReferralCode() {
        guard referralCode.count == 8 else {
            referralMessage = BrickValLocalization.localized("Enter the 8-character invite code.")
            return
        }
        guard coordinator?.clerk?.user != nil else {
            referralMessage = BrickValLocalization.localized("Sign in to apply your invite code.")
            presentSignIn()
            return
        }
        Task { await claimReferralCode() }
    }

    private func claimReferralCode() async {
        let normalizedCode = referralCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard normalizedCode.count == 8 else { return }
        router.pendingReferralCode = normalizedCode
        isClaimingReferral = true
        referralMessage = nil
        coordinator?.analytics.capture(PostHogEvent.referralClaimAttempted, properties: ["source": "onboarding"])
        defer { isClaimingReferral = false }

        do {
            let response = try await api.claimReferralCode(
                normalizedCode,
                InstallationIdentity.current()
            )
            guard response.claimed || ["claimed", "qualified", "already_claimed"].contains(response.status) else {
                referralMessage = BrickValLocalization.localized("That invite code could not be claimed.")
                return
            }
            monetization.applyReferralStatus(response.referral)
            router.clearPendingReferral()
            coordinator?.analytics.capture(PostHogEvent.referralClaimed, properties: ["source": "onboarding"])
            finishOnboarding()
        } catch let error as APIError where error.statusCode == 422 || error.statusCode == 409 {
            referralMessage = error.localizedDescription
        } catch {
            referralMessage = BrickValLocalization.localized("We couldn't apply the invite code. You can skip and try again from Profile.")
        }
    }

    private func completeReferralOnboardingIfPossible() async {
        guard coordinator?.clerk?.user != nil else { return }
        do {
            let response = try await api.completeReferralOnboarding()
            preferences.referralOnboardingCompletionPending = false
            monetization.applyReferralStatus(response.referral)
            coordinator?.analytics.capture(
                PostHogEvent.referralOnboardingCompleted,
                properties: ["qualified": response.qualified, "reward_granted": response.rewardGranted]
            )
        } catch {
            // The pending flag is retried on the next signed-in app activation.
        }
    }
}

private enum OnboardingStep: Int, CaseIterable, Identifiable {
    case video
    case lot
    case personalScan
    case value
    case scanReveal
    case trust
    case account
    case referral

    var id: Self { self }

    var isDetailStep: Bool {
        switch self {
        case .value, .scanReveal, .trust: true
        default: false
        }
    }

    var progressIndex: Int? {
        switch self {
        case .value: 0
        case .scanReveal: 1
        case .trust: 2
        case .account: 0
        case .referral: 1
        default: nil
        }
    }

    var analyticsName: String {
        switch self {
        case .video: "video"
        case .lot: "guess_lot"
        case .personalScan: "personal_scan"
        case .value: "value"
        case .scanReveal: "scan_reveal"
        case .trust: "trust"
        case .account: "account"
        case .referral: "referral"
        }
    }
}

private enum OnboardingAuthProvider: String, Hashable {
    case apple
    case google
}

private enum OnboardingSheet: String, Identifiable {
    case auth

    var id: String { rawValue }
}

private struct OnboardingDemoScreen: View {
    @Environment(NotificationCoordinator.self) private var notifications
    @Environment(PreferencesStore.self) private var preferences
    let playsVideo: Bool
    let getStarted: () -> Void
    let signIn: () -> Void

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content(availableHeight: proxy.size.height)
            }
            .scrollIndicators(.hidden)
            .coordinateSpace(name: "onboarding.reminderViewport")
        }
        .onChange(of: playsVideo, initial: true) { _, active in
            guard active else { return }
            notifications.prepareRetentionEligibility(onboardingCompleted: preferences.hasCompletedOnboarding,
                                                      isReplay: preferences.isReplayingOnboarding)
        }
    }

    private func content(availableHeight: CGFloat) -> some View {
        let videoHeight = min(470, max(288, availableHeight * 0.53))
        let topSpacing = availableHeight >= 760
            ? min(44, availableHeight * 0.05)
            : 0

        return VStack(spacing: BrickValStyle.Primitive.space16) {
            Spacer(minLength: topSpacing)
                .frame(height: topSpacing)

            LoopingOnboardingVideo(isActive: playsVideo)
                .frame(width: videoHeight * (480.0 / 810.0), height: videoHeight)
                .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .stroke(Color.primary.opacity(0.10), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.10), radius: 20, y: 10)
                .accessibilityIdentifier("onboarding.video")

            Text("LEGO collecting\nmade easy")
                .font(.system(.title, design: .rounded, weight: .bold))
                .foregroundStyle(.black)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            Text("Scan minifigures or enter a set number.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            VStack(spacing: 2) {
                Button("Get Started", action: getStarted)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(Color.black, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    .accessibilityIdentifier("onboarding.getStarted")

                Button(action: signIn) {
                    HStack(spacing: 3) {
                        Text("Already have an account?")
                            .foregroundStyle(.secondary)
                        Text("Sign In")
                            .fontWeight(.semibold)
                            .foregroundStyle(.black)
                    }
                }
                .buttonStyle(.plain)
                .tint(.black)
                .font(.subheadline)
                .frame(minHeight: 44)
                .accessibilityLabel("Already have an account? Sign in")
                .accessibilityHint("Opens email, Apple, and Google sign-in options")
                .accessibilityIdentifier("onboarding.signIn")

                PurchaseRestoreButton()
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.black)
                    .accessibilityIdentifier("onboarding.restore")
            }
            if playsVideo && !preferences.isReplayingOnboarding {
                RetentionReminderInvitationView(onLightBackground: true, onboardingViewportHeight: availableHeight)
            }
        }
        .padding(.horizontal, BrickValStyle.Primitive.space24)
        .padding(.top, BrickValStyle.Primitive.space12)
        .padding(.bottom, BrickValStyle.Primitive.space8)
        .frame(maxWidth: .infinity, minHeight: availableHeight)
    }
}

private struct OnboardingDetailSequence: View {
    let step: OnboardingStep
    let advance: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            OnboardingProgressBar(currentIndex: step.progressIndex ?? 0)
                .padding(.horizontal, BrickValStyle.Primitive.space24)
                .padding(.top, BrickValStyle.Primitive.space12)

            ZStack {
                detailScreen
                    .id(step)
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Button(step == .trust ? "Done" : "Next", action: advance)
                .buttonStyle(.borderedProminent)
                .tint(BrickValStyle.Semantic.textPrimary)
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .padding(BrickValStyle.Primitive.space24)
                .accessibilityIdentifier("onboarding.detailContinue")
        }
    }

    @ViewBuilder
    private var detailScreen: some View {
        switch step {
        case .value:
            OnboardingValueScreen()
        case .scanReveal:
            OnboardingScanRevealScreen()
        case .trust:
            OnboardingTrustScreen()
        default:
            EmptyView()
        }
    }
}

private struct OnboardingProgressBar: View {
    @Environment(\.brickValAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let currentIndex: Int
    var stepCount = 3

    var body: some View {
        HStack(spacing: BrickValStyle.Primitive.space8) {
            ForEach(0..<stepCount, id: \.self) { index in
                Capsule()
                    .fill(index <= currentIndex ? accent : BrickValStyle.Semantic.divider)
                    .frame(height: 4)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.28), value: currentIndex)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Onboarding progress")
        .accessibilityValue("Step \(currentIndex + 1) of \(stepCount)")
    }
}

private struct OnboardingHero: View {
    let title: LocalizedStringResource
    let subtitle: LocalizedStringResource

    var body: some View {
        VStack(spacing: BrickValStyle.Primitive.space8) {
            Text(title)
                .font(.system(size: 29, weight: .bold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            Text(subtitle)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct OnboardingValueScreen: View {
    var body: some View {
        VStack(spacing: BrickValStyle.Primitive.space24) {
            OnboardingHero(
                title: "Know what your LEGO is worth",
                subtitle: "Scan minifigures or enter a set number."
            )
            VStack(alignment: .leading, spacing: BrickValStyle.Primitive.space12) {
                Image("OnboardingR2D2")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 210)
                    .frame(maxWidth: .infinity)
                Text("Example · New / sealed · BrickLink").font(.caption.bold()).foregroundStyle(.secondary)
                Text("75308  R2-D2").font(.title2.bold())
                HStack {
                    Text("Average sold price").foregroundStyle(.secondary)
                    Spacer()
                    BrickValCurrencyText(214)
                        .font(.title.bold())
                        .monospacedDigit()
                }
                Text("We use the average of recent sold prices. If sold data isn't available, we clearly label the average asking price from active listings.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding()
            .background(.white, in: .rect(cornerRadius: 22))
            .overlay { RoundedRectangle(cornerRadius: 22).stroke(BrickValStyle.Semantic.divider) }
        }
        .padding(BrickValStyle.Primitive.space24)
    }
}

private struct OnboardingScanRevealScreen: View {
    @Environment(\.brickValAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scanning = false

    var body: some View {
        VStack(spacing: BrickValStyle.Primitive.space24) {
            OnboardingHero(
                title: "Scan. Confirm. Reveal.",
                subtitle: "BrickValue gets from camera to market value in seconds."
            )
            ZStack {
                RoundedRectangle(cornerRadius: 36).fill(BrickValStyle.Primitive.gray900)
                Image(systemName: "viewfinder")
                    .font(.system(size: 150, weight: .ultraLight))
                    .foregroundStyle(.white.opacity(0.8))
                Capsule()
                    .fill(accent)
                    .frame(height: 3)
                    .padding(.horizontal, 28)
                    .offset(y: scanning ? 120 : -120)
            }
            .frame(maxWidth: 270, maxHeight: 430)
        }
        .padding(BrickValStyle.Primitive.space24)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                scanning = true
            }
        }
    }
}

private struct OnboardingTrustScreen: View {
    @Environment(\.brickValAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAnimating = false

    var body: some View {
        VStack(spacing: BrickValStyle.Primitive.space32) {
            OnboardingHero(
                title: "Real Market Data",
                subtitle: "We use the average of recent sold prices. If sold data isn't available, we clearly label the average asking price from active listings."
            )
            ZStack {
                Circle()
                    .stroke(BrickValStyle.Semantic.divider, lineWidth: 2)
                    .frame(width: 250, height: 250)
                    .scaleEffect(isAnimating ? 1.04 : 0.96)
                    .opacity(isAnimating ? 0.7 : 1)
                Circle()
                    .fill(accent.opacity(isAnimating ? 0.14 : 0.08))
                    .frame(width: 172, height: 172)
                    .scaleEffect(isAnimating ? 1.06 : 0.94)
                Image("OnboardingShield")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 110)
                    .scaleEffect(isAnimating ? 1.02 : 1)
                Image("OnboardingBrickLink")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 130)
                    .offset(x: -85, y: -105)
                    .scaleEffect(isAnimating ? 1.03 : 1)
                Image("OnboardingBrickset")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 115)
                    .offset(x: 95, y: 105)
                    .scaleEffect(isAnimating ? 1.03 : 1)
            }
        }
        .padding(BrickValStyle.Primitive.space24)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                isAnimating = true
            }
        }
    }
}

private struct OnboardingAccountScreen: View {
    @Environment(\.appSDKCoordinator) private var coordinator
    let authenticatingProvider: OnboardingAuthProvider?
    let back: () -> Void
    let signInWithApple: () -> Void
    let signInWithGoogle: () -> Void
    let skip: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: BrickValStyle.Primitive.space16) {
            HStack(spacing: BrickValStyle.Primitive.space16) {
                Button(action: back) {
                    Image(systemName: "chevron.left")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.black)
                        .frame(width: 44, height: 44)
                        .background(Color(uiColor: .secondarySystemBackground), in: Circle())
                }
                .accessibilityLabel("Back to introduction")

                OnboardingProgressBar(currentIndex: 0, stepCount: 2)
            }

            Text("Save your progress")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .foregroundStyle(.black)
                .accessibilityAddTraits(.isHeader)

            Spacer()

            VStack(spacing: BrickValStyle.Primitive.space12) {
                providerButton(
                    title: "Sign in with Apple",
                    provider: .apple,
                    foreground: .white,
                    background: .black,
                    border: .clear,
                    action: signInWithApple
                )

                providerButton(
                    title: "Sign in with Google",
                    provider: .google,
                    foreground: .black,
                    background: .white,
                    border: .black,
                    action: signInWithGoogle
                )

                Button(action: skip) {
                    HStack(spacing: 4) {
                        Text("Want to sign in later?")
                            .foregroundStyle(.secondary)
                        Text("Skip for now")
                            .fontWeight(.semibold)
                            .foregroundStyle(.black)
                            .underline()
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .font(.subheadline)
                .accessibilityLabel("Skip sign-in for now")
                .accessibilityIdentifier("onboarding.account.skip")
            }

            Spacer()
        }
        .padding(.horizontal, BrickValStyle.Primitive.space24)
        .padding(.top, BrickValStyle.Primitive.space12)
        .padding(.bottom, BrickValStyle.Primitive.space24)
    }

    private func providerButton(
        title: LocalizedStringResource,
        provider: OnboardingAuthProvider,
        foreground: Color,
        background: Color,
        border: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: BrickValStyle.Primitive.space12) {
                providerIcon(provider)
                    .frame(width: 26, height: 26)

                Text(title)
                    .font(.headline.weight(.semibold))

                Spacer(minLength: 0)
            }
            .foregroundStyle(foreground)
            .padding(.horizontal, BrickValStyle.Primitive.space24)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(background, in: Capsule())
            .overlay {
                Capsule().stroke(border, lineWidth: 1.5)
            }
            .overlay {
                if authenticatingProvider == provider {
                    ProgressView()
                        .tint(foreground)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(background.opacity(0.94), in: Capsule())
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(authenticatingProvider != nil)
        .accessibilityIdentifier("onboarding.\(provider == .apple ? "apple" : "google")")
    }

    @ViewBuilder
    private func providerIcon(_ provider: OnboardingAuthProvider) -> some View {
        switch provider {
        case .apple:
            Image(systemName: "apple.logo")
                .font(.title2)
                .accessibilityHidden(true)
        case .google:
            AsyncImage(url: coordinator?.clerk?.publishableKey.isEmpty == false ? OAuthProvider.google.iconImageUrl : nil) { phase in
                if case .success(let image) = phase {
                    image.resizable().scaledToFit()
                } else {
                    Text("G")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.blue, .red, .yellow, .green],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            }
            .accessibilityHidden(true)
        }
    }
}

private struct OnboardingReferralScreen: View {
    @Environment(\.brickValAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var code: String
    let message: String?
    let isClaiming: Bool
    let isSignedIn: Bool
    let isPreview: Bool
    let back: () -> Void
    let apply: () -> Void
    let signIn: () -> Void
    let skip: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: BrickValStyle.Primitive.space16) {
            HStack(spacing: BrickValStyle.Primitive.space16) {
                Button(action: back) {
                    Image(systemName: "chevron.left")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.black)
                        .frame(width: 44, height: 44)
                        .background(Color(uiColor: .secondarySystemBackground), in: Circle())
                }
                .accessibilityLabel("Back to account setup")

                OnboardingProgressBar(currentIndex: 1, stepCount: 2)
            }

            Text("Have an invite code?")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .foregroundStyle(.black)
                .accessibilityAddTraits(.isHeader)

            Text("Enter a friend's code to support their BrickValue rewards. You can also skip this step.")
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 12)

            VStack(alignment: .leading, spacing: BrickValStyle.Primitive.space12) {
                TextField("8-character code", text: $code)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(.title3.weight(.semibold).monospaced())
                    .padding(.horizontal, 16)
                    .frame(minHeight: 56)
                    .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(code.isEmpty ? Color.black.opacity(0.12) : accent, lineWidth: 1.5)
                    }
                    .onChange(of: code) { _, newValue in
                        code = String(newValue.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(8))
                    }

                if let message {
                    Text(message)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                }

                Button(action: apply) {
                    HStack {
                        if isClaiming {
                            ProgressView().tint(.white)
                        } else {
                            Text(isPreview ? "Preview code" : (isSignedIn ? "Apply code" : "Sign in to apply"))
                                .font(.headline.weight(.semibold))
                        }
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(accent, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .disabled(isClaiming || code.count != 8)
                .accessibilityHint(
                    isPreview
                        ? "Shows that invite codes are disabled in preview"
                        : (isSignedIn ? "Attaches this invite to your account" : "Opens sign-in before applying the invite")
                )

                Button("Skip", action: skip)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityIdentifier("onboarding.referral.skip")
            }

            Spacer()
        }
        .padding(.horizontal, BrickValStyle.Primitive.space24)
        .padding(.top, BrickValStyle.Primitive.space12)
        .padding(.bottom, BrickValStyle.Primitive.space24)
    }
}

private struct LoopingOnboardingVideo: View {
    let isActive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var player = AVQueuePlayer()
    @State private var looper: AVPlayerLooper?
    @State private var isPlaying = false
    @State private var failedToLoad = false

    var body: some View {
        ZStack {
            BrickValStyle.Primitive.black

            if failedToLoad {
                ContentUnavailableView(
                    "Demo unavailable",
                    systemImage: "play.slash",
                    description: Text("You can continue into BrickValue.")
                )
                .foregroundStyle(.white)
            } else {
                OnboardingPlayerLayer(player: player)

                if reduceMotion && !isPlaying {
                    Button("Play demo", systemImage: "play.fill") {
                        isPlaying = true
                        player.play()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.white)
                    .foregroundStyle(.black)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("BrickValue scanning demonstration")
        .task {
            configurePlayer()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, isActive, (!reduceMotion || isPlaying) {
                player.play()
            } else {
                player.pause()
            }
        }
        .onChange(of: isActive) { _, active in
            if active, scenePhase == .active, (!reduceMotion || isPlaying) {
                player.play()
            } else {
                player.pause()
            }
        }
        .onDisappear {
            player.pause()
        }
    }

    private func configurePlayer() {
        guard looper == nil else { return }
        guard let url = Bundle.main.url(forResource: "OnboardingDemo", withExtension: "mp4") else {
            failedToLoad = true
            return
        }

        player.isMuted = true
        looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        guard !reduceMotion, isActive else { return }
        isPlaying = true
        player.play()
    }
}

private struct OnboardingPlayerLayer: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerLayerView {
        let view = PlayerLayerView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ view: PlayerLayerView, context: Context) {
        view.playerLayer.player = player
    }
}

private final class PlayerLayerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }

    var playerLayer: AVPlayerLayer {
        layer as! AVPlayerLayer
    }
}

// Fixed sample only. No scanner access, uploads, collection writes or live scan events.
private struct OnboardingLotDemo: View {
    let transitionID: Namespace.ID
    let finish: () -> Void
    let track: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(PreferencesStore.self) private var preferences
    @State private var sound = SoundEffectPlayer()
    @State private var guess: Int?
    @State private var beam = 0.0
    @State private var active: Int?
    @State private var count = 0
    @State private var flight: CGFloat = 0
    @State private var stage = BulkRevealVisualStage.scanning
    @State private var animatedTotal = 0
    private let mint = Color(red: 0.38, green: 1, blue: 0.71)
    private let gold = Color(red: 1, green: 0.79, blue: 0.32)
    // BrickLink sold_used.qty_avg_price, 2026-12-24, rounded to USD cents per figure.
    // Comparable catalog entries in photo order (some accessories differ):
    // sh0047, sh0010, sh0025a, sh0009, sh0015, sh0145.
    private let figures: [(x: CGFloat, y: CGFloat, price: Int)] = [
        (0.163, 0.245, 1242), (0.50, 0.245, 1060), (0.837, 0.245, 1638),
        (0.163, 0.735, 1720), (0.50, 0.735, 930), (0.837, 0.735, 2719)
    ]
    private var total: Int { figures.prefix(count).reduce(0) { $0 + $1.price } }
    private var best: Int { figures.map(\.price).max() ?? 0 }
    private func usd(_ cents: Int) -> String {
        (Double(cents) / 100).formatted(.currency(code: "USD").locale(Locale(identifier: "en_US")))
    }
    private var bestPrice: String { usd(best) }
    private var complete: Bool { stage == .completed }
    private var choosing: Bool { guess == nil }
    private let settleDuration = 0.52

    var body: some View {
        GeometryReader { proxy in
            let side = min(430, proxy.size.width - 40, max(215, proxy.size.height - 330))
            ScrollView {
                VStack(spacing: 16) {
                    HStack {
                        Label("Bulk scan", systemImage: "viewfinder")
                            .font(.headline)
                        Spacer()
                    }
                    Spacer(minLength: 0)
                    // Keep the same photo and header in layout as the card settles.
                    hud
                        .opacity(choosing ? 0 : 1)
                        .frame(height: choosing ? 0 : 68)
                        .accessibilityHidden(choosing)
                    photo(side: side)
                        .matchedGeometryEffect(id: "scanStage", in: transitionID, properties: reduceMotion ? [] : .frame)
                        .rotationEffect(.degrees(choosing && !reduceMotion ? -4 : 0))
                        .scaleEffect(choosing && !reduceMotion ? 0.86 : 1)
                    Text("Average BrickLink sold prices for similar used figures (USD)")
                        .font(.footnote.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("lot.source")
                    VStack(spacing: 14) { controls }
                        .frame(minHeight: 148)
                        .id(choosing ? "guess" : complete ? "result" : "scanning")
                        .transition(.opacity)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .frame(maxWidth: 520, minHeight: proxy.size.height)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .background((choosing ? Color(white: 0.97) : Color(red: 0.035, green: 0.053, blue: 0.048)).ignoresSafeArea())
        .environment(\.colorScheme, choosing ? .light : .dark)
        .foregroundStyle(choosing ? Color.black : Color.white)
        .tint(choosing ? Color.black : mint)
        .multilineTextAlignment(.center)
        .task(id: guess) {
            guard guess != nil else { return }
            do { try await reveal() } catch { return }
        }
    }

    private var hud: some View {
        VStack(spacing: 3) {
            Text("Lot value").font(.caption.bold()).foregroundStyle(.secondary)
            HStack {
                Text(verbatim: usd(total)).foregroundStyle(mint)
                    .contentTransition(.numericText())
                Text(verbatim: "·  \(count)/6").foregroundStyle(.secondary).font(.subheadline)
            }
            .font(.system(.title, design: .rounded).bold().monospacedDigit())
            .environment(\.layoutDirection, .leftToRight)
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .padding(.horizontal, 36).frame(height: 68)
        .background(.white.opacity(0.07), in: Capsule())
        .overlay(Capsule().stroke(mint.opacity(0.25)))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var controls: some View {
        if choosing {
            Text("Guess the lot value").font(.largeTitle.bold())
            Text("Pick a range to reveal all six prices.").foregroundStyle(.secondary)
            HStack(spacing: 8) {
                ForEach(0..<3) { i in
                    Button {
                        track("guess_\(i)")
                        withAnimation(reduceMotion ? nil : .timingCurve(0.22, 0.8, 0.25, 1, duration: settleDuration)) {
                            guess = i
                            preferences.isShowingDarkOnboarding = true
                        }
                    } label: {
                        Text(verbatim: ["< $40", "$40–79", "$80+"][i])
                            .font(.headline).lineLimit(1).minimumScaleFactor(0.65)
                            .frame(maxWidth: .infinity, minHeight: 58)
                            .background(.white, in: .rect(cornerRadius: 16))
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(.black.opacity(0.12)))
                    }
                    .accessibilityIdentifier("lot.guess.\(i)")
                }
            }
        } else if complete {
            if guess == (total < 4000 ? 0 : total < 8000 ? 1 : 2) {
                Text("You got it!").font(.headline)
            }
            Label("Top find \(bestPrice)", systemImage: "star.fill")
                .foregroundStyle(gold).font(.headline)
            Button {
                track("continue")
                preferences.isShowingDarkOnboarding = false
                finish()
            } label: {
                Text("Scan yours with BrickValue").font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(mint, in: .rect(cornerRadius: 17)).foregroundStyle(.black)
            }
            .matchedGeometryEffect(id: "scanAction", in: transitionID, properties: reduceMotion ? [] : .frame)
            .accessibilityIdentifier("lot.continue")
        } else {
            Text("Scanning your lot").font(.headline)
            ProgressView(value: Double(count), total: 6).tint(mint).frame(maxWidth: 220)
        }
    }

    private func photo(side: CGFloat) -> some View {
        ZStack {
            lotImage(side)
            if !choosing {
                if let active {
                    let f = figures[active]
                    Color.black.opacity(0.54)
                    lotImage(side).mask {
                        RoundedRectangle(cornerRadius: 14)
                            .frame(width: side * 0.29, height: side * 0.40)
                            .position(x: side * f.x, y: side * f.y)
                    }
                }
                if stage == .scanning && !reduceMotion {
                    LinearGradient(colors: [.clear, mint.opacity(0.48)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 54)
                        .overlay(alignment: .bottom) {
                            Rectangle().fill(.white).frame(height: 2).shadow(color: mint, radius: 6)
                        }
                        .position(x: side / 2, y: side * beam - 27)
                }
                ForEach(figures.indices, id: \.self) { i in
                    detection(i, side: side)
                }
            }
            if stage == .jackpot {
                Color.black.opacity(0.8)
                VStack {
                    Text(verbatim: usd(animatedTotal))
                        .font(.system(size: 56, weight: .heavy, design: .rounded))
                        .contentTransition(.numericText()).foregroundStyle(mint)
                    Text("\(count) figures valued").font(.headline)
                    Label("Top find \(bestPrice)", systemImage: "star.fill").foregroundStyle(gold)
                }
            }
        }
        .frame(width: side, height: side)
        .clipShape(.rect(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).stroke(.white.opacity(choosing ? 1 : 0.14), lineWidth: choosing ? 6 : 1))
        .shadow(color: .black.opacity(0.18), radius: 15, y: 9)
        .overlay {
            if let active, !reduceMotion {
                let f = figures[active]
                Text(verbatim: "+" + usd(f.price)).font(.caption.bold())
                    .padding(8).background(mint, in: Capsule()).foregroundStyle(.black)
                    .position(x: side * f.x, y: side * f.y)
                    .modifier(BulkValueFlightEffect(progress: flight,
                        delta: CGSize(width: side * (0.5 - f.x), height: -50 - side * f.y), arcHeight: 30))
                    .opacity(stage == .transferringValue ? 1 - flight : 0).accessibilityHidden(true)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func lotImage(_ side: CGFloat) -> some View {
        Image("OnboardingLot").resizable().frame(width: side, height: side).accessibilityHidden(true)
    }

    @ViewBuilder private func detection(_ i: Int, side: CGFloat) -> some View {
        let f = figures[i]
        let focused = active == i
        let winner = complete && f.price == best
        let color = winner ? gold : mint
        if i < detected {
            RoundedRectangle(cornerRadius: 14)
                .stroke(color, lineWidth: focused || winner ? 2.5 : 1.6)
                .shadow(color: color, radius: focused ? 7 : 1)
                .frame(width: side * 0.29, height: side * 0.40)
                .position(x: side * f.x, y: side * f.y)
                .transition(reduceMotion ? .identity : .opacity)
                .accessibilityHidden(true)
        }
        if i < count || focused {
            HStack(spacing: 3) {
                if winner { Image(systemName: "star.fill").font(.caption2) }
                Text(verbatim: usd(f.price))
            }
            .font(.system(size: 15, weight: .bold, design: .rounded))
            .foregroundStyle(focused || winner ? Color.black : color)
            .lineLimit(1).minimumScaleFactor(0.65).frame(maxWidth: side * 0.25)
            .padding(.horizontal, 5).padding(.vertical, 5)
            .background(focused || winner ? color : Color.black.opacity(0.91), in: Capsule())
            .position(x: side * f.x, y: side * (f.y + 0.19))
            .transition(.opacity)
        }
    }

    @State private var detected = 0

    @MainActor private func reveal() async throws {
        if !reduceMotion {
            try await Task.sleep(for: .seconds(settleDuration))
            let pass = BulkRevealSession.scanPassDuration
            withAnimation(.linear(duration: pass)) { beam = 1 }
            var previous = 0.0
            for (index, fraction) in [0.21, 0.26, 0.31, 0.69, 0.74, 0.79].enumerated() {
                try await Task.sleep(for: .seconds(pass * (fraction - previous)))
                withAnimation(.easeOut(duration: 0.18)) { detected = index + 1 }
                previous = fraction
            }
            try await Task.sleep(for: .seconds(pass * (1 - previous)))
            let duration = BulkRevealSession.valueTransferDuration
            for i in figures.indices {
                flight = 0
                stage = .presentingValue
                withAnimation(.easeOut(duration: 0.14)) { active = i }
                try await Task.sleep(for: .seconds(BulkRevealSession.stepInterval(for: figures.count) - duration))
                stage = .transferringValue
                withAnimation(.easeInOut(duration: duration)) { flight = 1 }
                try await Task.sleep(for: .seconds(duration))
                withAnimation(.easeOut(duration: 0.15)) { count = i + 1 }
                if preferences.scanSoundsEnabled { sound.play(.bulkResultCashRegister) }
            }
            active = nil
            stage = .jackpot
            try await Task.sleep(for: .milliseconds(50))
            withAnimation(.easeOut(duration: 0.9)) { animatedTotal = total }
            try await Task.sleep(for: .seconds(BulkRevealSession.jackpotDuration - 0.05))
        }
        try Task.checkCancellation()
        detected = figures.count
        count = figures.count
        withAnimation(reduceMotion ? nil : .easeOut(duration: BulkRevealSession.returnDuration)) { stage = .completed }
        track("result")
    }
}

private struct PersonalScanPreview: View {
    let transitionID: Namespace.ID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let skip: () -> Void
    let finish: () -> Void
    @Environment(\.openURL) private var openURL
    @State private var denied = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.appSDKCoordinator) private var coordinator
    @State private var camera = CameraService()
    @State private var store = ScanStore()
    @State private var cameraRequested = true
    @State private var live = false
    @State private var selection: PhotosPickerItem?
    @State private var processing = false
    @State private var message: String?
    @State private var scanTask: Task<Void, Never>?
    @State private var completed = false

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 18) {
                    Spacer(minLength: 12)
                    Text("Now scan your minifigure!")
                        .font(.largeTitle.bold())
                    Text("Preview detections here. Rescan with Pro for names and prices.")
                        .foregroundStyle(.secondary)
                    ZStack {
                        if live {
                            CameraPreview(session: camera.sessionBox.session)
                                .postHogMask()
                        } else {
                            LinearGradient(colors: [Color(white: 0.97), Color(red: 0.9, green: 0.95, blue: 0.93)], startPoint: .top, endPoint: .bottom)
                            if processing {
                                ProgressView("Preparing your preview").tint(.black)
                            } else {
                                Image(systemName: "viewfinder")
                                    .font(.system(size: 108, weight: .ultraLight))
                                    .foregroundStyle(.secondary)
                                    .overlay { Image(systemName: "person.fill").font(.largeTitle) }
                            }
                        }
                    }
                    .animation(.easeOut(duration: reduceMotion ? 0.14 : 0.32), value: live)
                    .frame(height: min(370, max(170, proxy.size.height * 0.39)))
                    .clipShape(.rect(cornerRadius: 26))
                    .overlay(RoundedRectangle(cornerRadius: 26).stroke(.black.opacity(0.08)))
                    .shadow(color: .black.opacity(0.08), radius: 15, y: 8)
                    .matchedGeometryEffect(id: "scanStage", in: transitionID, properties: reduceMotion ? [] : .frame)
                    if let message { Text(message).font(.subheadline) }
                    Button {
                        if denied {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        } else if live {
                            scan(nil)
                        } else {
                            message = nil
                            cameraRequested = true
                        }
                    } label: {
                        Group {
                            if denied {
                                Label("Open camera settings", systemImage: "gear")
                            } else if !cameraRequested && !processing {
                                Label("Try again", systemImage: "arrow.clockwise")
                            } else {
                                Label("Scan", systemImage: "camera.fill")
                            }
                        }
                        .font(.headline).foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(Color(red: 0.38, green: 1, blue: 0.71), in: .rect(cornerRadius: 17))
                    }
                    .matchedGeometryEffect(id: "scanAction", in: transitionID, properties: reduceMotion ? [] : .frame)
                    .accessibilityIdentifier("personal.camera")
                    .disabled(processing || (cameraRequested && !live && !denied))
                    .opacity(processing ? 0.45 : 1)
                    PhotosPicker(selection: $selection, matching: .images) {
                        Label("Choose from Library", systemImage: "photo.on.rectangle")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .accessibilityIdentifier("personal.library")
                    .disabled(processing)
                    .opacity(processing ? 0.45 : 1)
                    Button(action: skip) {
                        Text("Skip for now")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .accessibilityIdentifier("personal.skip")
                    Spacer(minLength: 12)
                }
                .padding(.horizontal, 24)
                .frame(maxWidth: 520, minHeight: proxy.size.height)
                .frame(maxWidth: .infinity)
            }
        }
        .background(Color.white.ignoresSafeArea())
        .foregroundStyle(.black).tint(.black)
        .multilineTextAlignment(.center)
        .onChange(of: selection) { _, item in
            if let item { selection = nil; scan(item) }
        }
        .task(id: cameraRequested && scenePhase == .active) {
            guard cameraRequested, scenePhase == .active else {
                live = false
                await camera.stop()
                return
            }
#if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-testPersonalLot") {
                live = true
                return
            }
#endif
            do {
                guard UIImagePickerController.isSourceTypeAvailable(.camera) else { throw CameraError.unavailable }
                if await camera.authorizationStatus() == .notDetermined {
                    // Let the shared frame settle before the system prompt interrupts rendering.
                    if !reduceMotion { try await Task.sleep(for: .milliseconds(420)) }
                    _ = await camera.requestAuthorization()
                }
                try Task.checkCancellation()
                let status = await camera.authorizationStatus()
                denied = status == .denied
                guard !denied else { return }
                try await camera.start()
                guard !Task.isCancelled else { await camera.stop(); return }
                live = true
            } catch {
                guard !Task.isCancelled else { return }
                cameraRequested = false
                message = error.localizedDescription
            }
        }
        .onDisappear {
            scanTask?.cancel()
            Task { await camera.stop() }
        }
        .fullScreenCover(item: $store.presentedBulkResults, onDismiss: {
            if completed { finish() } else { cameraRequested = true }
        }) { presentation in
            BulkScanResultsView(presentation: presentation, store: store, onboardingPreviewFinished: {
                completed = true
                store.presentedBulkResults = nil
            })
            .postHogMask()
        }
    }

    private func scan(_ item: PhotosPickerItem?) {
        guard !processing else { return }
        processing = true
        message = nil
        scanTask = Task {
            defer {
                processing = false
                if store.presentedBulkResults == nil && !Task.isCancelled { cameraRequested = true }
            }
            do {
                let data: Data
                if let item {
                    guard let imported = try await item.loadTransferable(type: Data.self) else { throw CameraError.invalidImage }
                    data = imported
                } else {
#if DEBUG
                    if ProcessInfo.processInfo.arguments.contains("-testPersonalLot"),
                       let example = UIImage(named: "ScanGuideGood")?.jpegData(compressionQuality: 0.95) {
                        data = example
                    } else {
                        data = try await camera.captureFrame()
                    }
#else
                    data = try await camera.captureFrame()
#endif
                }
                try Task.checkCancellation()
                cameraRequested = false
                live = false
                let source: BulkScanSource = item == nil ? .camera : .photoLibrary
                if try await store.prepareOnboardingPreview(data, source: source) {
                    coordinator?.analytics.capture(PostHogEvent.bulkPreviewStarted, properties: [
                        "source": item == nil ? "camera" : "photo_library",
                        "detected_count": store.presentedBulkResults?.regions.count ?? 0
                    ])
                } else {
                    message = BrickValLocalization.localized("No minifigures were found. Try a brighter photo with the figures separated and facing forward.")
                }
            } catch {
                guard !Task.isCancelled else { return }
                message = BrickValLocalization.localized("We couldn't read that photo. Choose another image and try again.")
            }
        }
    }
}
