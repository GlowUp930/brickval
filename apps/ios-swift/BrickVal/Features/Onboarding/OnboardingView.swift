import AVFoundation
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
    @Environment(EntitlementStore.self) private var entitlements
    @Environment(NotificationCoordinator.self) private var notifications
    @Environment(PreferencesStore.self) private var preferences
    @Environment(MonetizationStore.self) private var monetization
    @Environment(\.appSDKCoordinator) private var coordinator
    @Environment(\.brickValAPIClient) private var api
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step: OnboardingStep = .video
    // Where Back goes. Skip adds to it too, so Back returns to the screen that was skipped.
    @State private var path: [OnboardingStep] = []
    @State private var goal: PrimaryGoal?
    @State private var method: PriceMethod?
    @State private var lotGuess: Int?
    @State private var marketSlide = 0
    @State private var hasSeenTimeSaved = false
    @State private var isAdvancing = false
    @State private var isShowingScanPreview = false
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
        }
#endif
    }

    var body: some View {
        ZStack {
            switch step {
            case .goal:
                OnboardingGoalView(selection: goal, isAdvancing: isAdvancing) { answer in
                    advance(from: .goal, to: .personal) {
                        goal = answer
                        preferences.primaryGoal = answer
                    }
                }
                .transition(OnboardingMotion.handoff)
            case .personal:
                if let goal {
                    OnboardingPersonalView(goal: goal) { go(to: .method) }
                        .transition(OnboardingMotion.handoff)
                }
            case .method:
                if let goal {
                    OnboardingPriceMethodView(goal: goal, selection: method, isAdvancing: isAdvancing) { answer in
                        advance(from: .method, to: .answer) { method = answer }
                    }
                    .transition(OnboardingMotion.handoff)
                }
            case .answer:
                if let method {
                    OnboardingPriceAnswerView(method: method) { go(to: .lot) }
                        .transition(OnboardingMotion.handoff)
                }
            case .lot:
                if let goal {
                    OnboardingLotDemo(goal: goal, guess: $lotGuess, finish: { go(to: .timeSaved) }) { action in
                        var properties = stepAnalyticsProperties(for: .lot)
                        properties["action"] = action
                        coordinator?.analytics.capture("onboarding_lot_demo", properties: properties)
                    }
                    .transition(OnboardingMotion.handoff)
                }
            case .timeSaved:
                OnboardingTimeSavedView(
                    isReturning: hasSeenTimeSaved,
                    goal: goal,
                    landed: { hasSeenTimeSaved = true },
                    next: { go(to: .marketData) }
                )
                .transition(OnboardingMotion.handoff)
            case .marketData:
                OnboardingMarketDataView(slide: $marketSlide) { go(to: .personalScan) }
                    .transition(OnboardingMotion.handoff)
            case .personalScan:
                PersonalScanPreview(isShowingPreview: $isShowingScanPreview, skip: finishOnboarding) {
                    // A Pro member replaying the tour goes back to the app, not to an offer.
                    monetization.pendingScanPaywall = monetization.requiresProForApp(isPro: entitlements.isPro)
                    finishOnboarding()
                }
                .transition(OnboardingMotion.handoff)
            case .video, .account, .referral:
                OnboardingDemoScreen(
                    playsVideo: step == .video,
                    getStarted: start,
                    signIn: presentSignIn,
                    close: finishOnboarding
                )
                .postHogNoMask()
                .opacity(step == .video ? 1 : 0)
                .scaleEffect(reduceMotion || step == .video ? 1 : 0.985)
                .allowsHitTesting(step == .video)
                .accessibilityHidden(step != .video)
                .transition(OnboardingMotion.handoff)
                // This screen sets the size. At large text sizes the two hidden ones below are
                // taller than a small phone, and would push its top and bottom out of reach.
                .layoutPriority(1)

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
                    isSignedIn: coordinator?.signedInUserID != nil,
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
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .top) {
            if step.showsHeader && !isShowingScanPreview {
                OnboardingHeader(
                    goal: goal,
                    method: method,
                    showsTimeSaved: hasSeenTimeSaved,
                    emptyBrick: step == .personal
                        ? .black.opacity(0.26)
                        : step == .timeSaved ? Color(onboardingHex: 0x04123C).opacity(0.42) : Color(onboardingHex: 0xECECF1),
                    ink: step.isColoured ? .white : .black,
                    progress: (step.rawValue, OnboardingStep.personalScan.rawValue),
                    back: back,
                    skip: step == .personalScan ? nil : { go(to: .personalScan) }
                )
                .transition(.opacity)
            }
        }
        // The coloured screens ask for a light status bar, which must not turn the black text white.
        .environment(\.colorScheme, .light)
        .backgroundPreferenceValue(OnboardingAnchorKey.self) { anchors in
            OnboardingStage(step: step, goal: goal, anchors: anchors)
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
        .onDisappear {
            coordinator?.hangDiagnostics.record(.onboarding, .disappeared)
            // Reset only once the screen has gone, so it never flashes white on its way out.
            preferences.isShowingDarkOnboarding = false
        }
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
            guard previous == .auth, current == nil, coordinator?.signedInUserID != nil else { return }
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
        // The Pro screen already offers sign-in, restore and plans. A replay shows
        // the same flow, so people who updated the app can see it too.
        guard monetization.policy.requiresSubscription || preferences.isReplayingOnboarding else {
            showAccountStep()
            return
        }
        go(to: .goal)
    }

    /// Shows the answer for a moment, then moves on.
    private func advance(from current: OnboardingStep, to next: OnboardingStep, answer: () -> Void) {
        guard !isAdvancing else { return }
        withAnimation(.easeOut(duration: 0.18)) {
            isAdvancing = true
            answer()
        }
        Task {
            try? await Task.sleep(for: .milliseconds(240))
            guard step == current else { isAdvancing = false; return }
            go(to: next)
        }
    }

    private func go(to next: OnboardingStep) {
        guard next != step else { return }
        path.append(step)
        show(next)
    }

    private func back() {
        if step == .marketData, marketSlide > 0 {
            withAnimation(OnboardingMarketDataView.turn(reduceMotion)) { marketSlide -= 1 }
            return
        }
        show(path.popLast() ?? .video)
    }

    private func show(_ next: OnboardingStep) {
        // The tile opening into the page needs a little more ease at the start than a fade.
        let opensTile = !reduceMotion && (step == .goal && next == .personal || step == .personal && next == .goal)
        withAnimation(opensTile ? .timingCurve(0.32, 0.72, 0, 1, duration: 0.62) : OnboardingMotion.glide(reduceMotion)) {
            isAdvancing = false
            step = next
            preferences.isShowingDarkOnboarding = next.isColoured
        }
    }

    private func stepAnalyticsProperties(for step: OnboardingStep) -> [String: Any] {
        var properties: [String: Any] = [
            "step": step.analyticsName,
            "step_index": step.progressIndex ?? -1,
            "launch_kind": onboardingLaunchKind,
            "is_replay": preferences.isReplayingOnboarding,
            "onboarding_session_id": onboardingSessionID,
        ]
        properties["goal"] = goal?.rawValue
        properties["price_method"] = method?.rawValue
        return properties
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

    private func authenticate(with provider: OnboardingAuthProvider) {
        guard coordinator?.googleClientID == nil else {
            presentSignIn()
            return
        }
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
                guard !error.isSignInCancellation else { return }
                alertMessage = BrickValLocalization.localized("Sign-in didn’t complete. Check your connection and try again.")
            }
        }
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
                "signed_in": coordinator?.signedInUserID != nil,
                "launch_kind": launchKind,
                "is_replay": isReplay,
                "completion_path": coordinator?.signedInUserID != nil ? "signed_in" : "guest",
                "onboarding_session_id": onboardingSessionID,
            ]
        )
        if !monetization.policy.requiresSubscription, !isReplay, coordinator?.signedInUserID != nil {
            preferences.referralCompletionUserID = coordinator?.signedInUserID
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
        guard coordinator?.signedInUserID != nil else {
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
        guard coordinator?.signedInUserID != nil else { return }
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
    @Environment(\.appSDKCoordinator) private var coordinator
    let playsVideo: Bool
    let getStarted: () -> Void
    let signIn: () -> Void
    let close: () -> Void

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content(availableHeight: proxy.size.height)
            }
            .scrollIndicators(.hidden)
            .coordinateSpace(name: "onboarding.reminderViewport")
        }
        .overlay(alignment: .top) {
            if preferences.isReplayingOnboarding { closeButton }
        }
        .onChange(of: playsVideo, initial: true) { _, active in
            guard active else { return }
            notifications.prepareRetentionEligibility(onboardingCompleted: preferences.hasCompletedOnboarding,
                                                      isReplay: preferences.isReplayingOnboarding)
        }
    }

    /// Laid out like `OnboardingHeader`, so it sits where Back does on the next screens.
    private var closeButton: some View {
        Button(action: close) {
            Image(systemName: "xmark")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.black)
                .frame(width: 44, height: 44)
                .background(OnboardingPalette.fill, in: Circle())
        }
        .buttonStyle(OnboardingPressStyle())
        .accessibilityLabel("Close")
        .accessibilityIdentifier("onboarding.close")
        .padding(.leading, 12)
        // A row only as wide as the button can't move far enough from the iPad window buttons.
        .frame(maxWidth: .infinity, alignment: .leading)
        .clearOfWindowControls()
        .frame(height: OnboardingHeader.height)
        .frame(maxWidth: 520)
    }

    /// Asking someone signed in to sign in again makes a replay look like a lost account.
    private var isSignedInReplay: Bool {
        guard preferences.isReplayingOnboarding else { return false }
#if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-testSignedIn") { return true }
#endif
        return coordinator?.signedInUserID != nil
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
                Button(action: getStarted) {
                    Text("Get Started")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(Color.black, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(OnboardingPressStyle())
                .accessibilityIdentifier("onboarding.getStarted")

                if !isSignedInReplay {
                    Button(action: signIn) {
                        HStack(spacing: 3) {
                            Text("Already have an account?")
                                .foregroundStyle(.secondary)
                            Text("Sign In")
                                .fontWeight(.semibold)
                                .foregroundStyle(.black)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(OnboardingPressStyle())
                    .font(.subheadline)
                    .accessibilityLabel("Already have an account? Sign in")
                    .accessibilityHint("Opens Apple and Google sign-in options")
                    .accessibilityIdentifier("onboarding.signIn")
                }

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

private struct OnboardingProgressBar: View {
    @Environment(\.brickValAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let currentIndex: Int
    let stepCount: Int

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
            .clearOfWindowControls()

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
            .clearOfWindowControls()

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

                Button(action: skip) {
                    Text("Skip")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(OnboardingPressStyle())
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
            // The video's own backdrop, so the card never flashes black before it plays.
            Color(white: failedToLoad ? 0 : 0.8)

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
        view.fadeInWhenReady()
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

    private var readiness: NSKeyValueObservation?

    func fadeInWhenReady() {
        alpha = 0
        readiness = playerLayer.observe(\.isReadyForDisplay, options: [.initial, .new]) { [weak self] _, _ in
            Task { @MainActor in
                guard let self, self.playerLayer.isReadyForDisplay else { return }
                self.readiness = nil
                UIView.animate(withDuration: 0.3) { self.alpha = 1 }
            }
        }
    }
}

// Fixed sample only. No scanner access, uploads, collection writes or live scan events.
private struct OnboardingLotDemo: View {
    let goal: PrimaryGoal
    @Binding var guess: Int?
    let finish: () -> Void
    let track: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(PreferencesStore.self) private var preferences
    @State private var sound = SoundEffectPlayer()
    @State private var hasStarted = false
    @State private var beam = 0.0
    @State private var active: Int?
    @State private var count = 0
    @State private var flight: CGFloat = 0
    @State private var stage = BulkRevealVisualStage.scanning
    @State private var animatedTotal = 0
    private let mint = OnboardingPalette.mint
    private let gold = OnboardingPalette.amber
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
    /// Whole dollars above the top of the range they picked. Nil in the last range, which is the right one.
    private var missedBy: Int? {
        guard let guess, guess < 2 else { return nil }
        return total / 100 - [40, 79][guess]
    }

    var body: some View {
        OnboardingScreen { height in
            VStack(spacing: 14) {
                ZStack(alignment: .top) {
                    if choosing {
                        OnboardingTitle(text: "Guess the lot value", subtitle: "Pick a range to reveal all six prices.", centered: true)
                            .transition(OnboardingMotion.handoff)
                    } else {
                        hud.transition(.opacity)
                    }
                }
                .frame(minHeight: 84, alignment: .top)
                .modifier(OnboardingEntrance(order: 0))
                photo(side: min(430, max(215, height - 156)))
                    .modifier(OnboardingEntrance(order: 1))
                Text("Average BrickLink sold prices for similar used figures (USD), \(OnboardingSample.priceDate, format: .dateTime.day().month(.abbreviated).year())")
                    .font(.footnote)
                    .foregroundStyle(OnboardingPalette.grey)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("lot.source")
                    .modifier(OnboardingEntrance(order: 2))
            }
        } footer: {
            // The same height for all three stages, so the photo never moves.
            VStack(spacing: 10) { controls }
                .frame(maxWidth: .infinity, minHeight: 182, alignment: .bottom)
                .id(choosing ? "guess" : complete ? "result" : "scanning")
                .transition(OnboardingMotion.handoff)
                .modifier(OnboardingEntrance(order: 3))
        }
        .foregroundStyle(.black)
        .task(id: guess) {
            defer { hasStarted = true }
            guard guess != nil else { return }
            // Coming back to this screen shows the prices without playing the scan again.
            guard hasStarted else { showResult(); return }
            do { try await reveal() } catch { return }
        }
    }

    private var hud: some View {
        VStack(spacing: 1) {
            Text("Lot value")
                .font(.footnote.weight(.medium))
                .foregroundStyle(OnboardingPalette.grey)
            HStack(spacing: 8) {
                Text(verbatim: usd(total))
                    .foregroundStyle(OnboardingPalette.green)
                    .contentTransition(.numericText())
                if !complete {
                    Text(verbatim: "\(count)/6")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(OnboardingPalette.grey)
                }
            }
            .font(.system(.title, design: .rounded).bold().monospacedDigit())
            .environment(\.layoutDirection, .leftToRight)
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .padding(.horizontal, 36)
        .frame(minWidth: 210, minHeight: 74)
        .background(OnboardingPalette.fill, in: .capsule)
        .overlay { Capsule().strokeBorder(OnboardingPalette.line) }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var controls: some View {
        if choosing {
            ForEach(0..<3) { i in
                OnboardingActionButton(title: ["< $40", "$40–79", "$80+"][i]) {
                    track("guess_\(i)")
                    withAnimation(OnboardingMotion.glide(reduceMotion)) { guess = i }
                }
                .accessibilityIdentifier("lot.guess.\(i)")
            }
        } else if complete {
            VStack(spacing: 4) {
                Group {
                    if let missedBy {
                        Text("Worth \("$\(missedBy)")+ more than you guessed!")
                    } else {
                        Text("You got it!")
                    }
                }
                .font(.title3.bold())
                Text(goal.lotReply(guessedRight: missedBy == nil))
                    .font(.subheadline)
                    .foregroundStyle(OnboardingPalette.grey)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 6)
            OnboardingActionButton(title: "See how much time that saves") {
                track("continue")
                finish()
            }
            .accessibilityIdentifier("lot.continue")
        } else {
            Text("Scanning your lot").font(.headline)
            ProgressView(value: Double(count), total: 6)
                .tint(.black)
                .frame(maxWidth: 220)
                .padding(.bottom, 24)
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
            try await Task.sleep(for: .seconds(0.45))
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
            withAnimation(.easeOut(duration: 0.3)) {
                active = nil
                stage = .jackpot
            }
            try await Task.sleep(for: .milliseconds(50))
            withAnimation(.easeOut(duration: 0.9)) { animatedTotal = total }
            try await Task.sleep(for: .seconds(BulkRevealSession.jackpotDuration - 0.05))
        }
        try Task.checkCancellation()
        withAnimation(reduceMotion ? nil : .easeOut(duration: BulkRevealSession.returnDuration)) { showResult() }
        track("result")
    }

    private func showResult() {
        detected = figures.count
        count = figures.count
        stage = .completed
    }
}

private struct PersonalScanPreview: View {
    @Binding var isShowingPreview: Bool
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
    // The photo stays on screen from the shutter to the results.
    @State private var captured: UIImage?

    var body: some View {
        ZStack {
            // Cleared once the preview covers it, so VoiceOver can't reach the buttons behind.
            let isCovered = store.presentedBulkResults != nil
            scanScreen
                .animation(OnboardingMotion.glide(reduceMotion).delay(isCovered ? 0.35 : 0)) { $0.opacity(isCovered ? 0 : 1) }
            // Shown in place rather than as a cover, so finishing fades straight
            // into the next screen instead of sliding back to this one.
            if let presentation = store.presentedBulkResults {
                BulkScanResultsView(presentation: presentation, store: store, preview: captured, onboardingPreviewFinished: finish)
                    .postHogMask()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .animation(OnboardingMotion.glide(reduceMotion), value: store.presentedBulkResults?.id)
        .onChange(of: store.presentedBulkResults?.id) { _, id in
            withAnimation(OnboardingMotion.glide(reduceMotion)) { isShowingPreview = id != nil }
            if id == nil { captured = nil; cameraRequested = true }
        }
    }

    private var scanScreen: some View {
        OnboardingScreen { _ in
            VStack(spacing: 18) {
                OnboardingTitle(
                    text: "Now scan your minifigure!",
                    subtitle: "Preview detections here. Rescan with Pro for names and prices.",
                    centered: true
                )
                .modifier(OnboardingEntrance(order: 0))
                viewfinder
                    .frame(minHeight: 200, maxHeight: 380)
                    .modifier(OnboardingEntrance(order: 1))
                if let message {
                    Text(message)
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } footer: {
            // SwiftUI keeps these buttons readable to VoiceOver when only the screen around
            // them fades out, so a hidden copy holds their place under the preview.
            if store.presentedBulkResults == nil { controls } else { controls.hidden() }
        }
        .foregroundStyle(.black)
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
                    // Let the screen settle before the system prompt interrupts rendering.
                    if !reduceMotion { try await Task.sleep(for: .milliseconds(620)) }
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
    }

    private var controls: some View {
        VStack(spacing: 4) {
            scanButton
            PhotosPicker(selection: $selection, matching: .images) {
                Text("Choose from Library")
                    .fontWeight(.medium)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .buttonStyle(OnboardingPressStyle())
            .accessibilityIdentifier("personal.library")
            .disabled(processing)
            .opacity(processing ? 0.45 : 1)
            Button(action: skip) {
                Text("Skip for now")
                    .foregroundStyle(OnboardingPalette.grey)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(OnboardingPressStyle())
            .accessibilityIdentifier("personal.skip")
        }
        .animation(.easeOut(duration: 0.2), value: processing)
        .modifier(OnboardingEntrance(order: 2))
    }

    private var viewfinder: some View {
        ZStack {
            if let captured {
                Color.clear
                    .overlay { Image(uiImage: captured).resizable().scaledToFill() }
                    .overlay(Color.black.opacity(0.45))
                    .postHogMask()
                    .accessibilityHidden(true)
            } else if live {
                CameraPreview(session: camera.sessionBox.session)
                    .background(OnboardingPalette.screenInk)
                    .postHogMask()
            } else {
                OnboardingPalette.fill
                if !processing {
                    Image(systemName: "person.fill")
                        .font(.system(size: 54))
                        .foregroundStyle(Color(onboardingHex: 0xB4B4BC))
                        .accessibilityHidden(true)
                }
            }
            if captured == nil {
                OnboardingViewfinder(corner: 32, lineWidth: 4, color: live ? OnboardingPalette.mint : Color(onboardingHex: 0xB4B4BC))
                    .padding(28)
            }
            if processing {
                HStack(spacing: 8) {
                    ProgressView().tint(OnboardingPalette.mint)
                    Text("Preparing your preview").font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .frame(minHeight: 42)
                .background(.black.opacity(0.78), in: .capsule)
                .accessibilityElement(children: .combine)
            }
        }
        .animation(.easeOut(duration: reduceMotion ? 0.14 : 0.32), value: live)
        .animation(.easeOut(duration: reduceMotion ? 0.14 : 0.32), value: processing)
        .animation(.easeOut(duration: reduceMotion ? 0.14 : 0.32), value: captured)
        .clipShape(.rect(cornerRadius: 26))
    }

    private var scanButton: some View {
        OnboardingActionButton(
            title: denied ? "Open camera settings" : !cameraRequested && !processing ? "Try again" : "Scan"
        ) {
            if denied {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            } else if live {
                scan(nil)
            } else {
                message = nil
                cameraRequested = true
            }
        }
        .accessibilityIdentifier("personal.camera")
        .disabled(processing || (cameraRequested && !live && !denied))
        .opacity(processing ? 0.45 : 1)
    }

    private func scan(_ item: PhotosPickerItem?) {
        guard !processing else { return }
        processing = true
        message = nil
        scanTask = Task {
            defer {
                processing = false
                if store.presentedBulkResults == nil && !Task.isCancelled {
                    captured = nil
                    cameraRequested = true
                }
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
                captured = await ScanPreviewPipeline.shared.image(for: data)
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
