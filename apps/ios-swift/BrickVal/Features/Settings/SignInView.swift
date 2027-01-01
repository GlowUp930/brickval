import AuthenticationServices
import SwiftUI

/// BrickValue's own sign-in: Apple or Google.
struct SignInView: View {
    @Environment(\.authorizationController) private var appleSignIn
    @Environment(\.webAuthenticationSession) private var browser
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @State private var model: SignInModel
    @State private var task: Task<Void, Never>?
    private let googleClientID: String
    private let finish: (SignInSession) -> Void

    init(
        googleClientID: String,
        model: SignInModel,
        finish: @escaping (SignInSession) -> Void
    ) {
        self.googleClientID = googleClientID
        self.finish = finish
        _model = State(initialValue: model)
    }

    var body: some View {
        GeometryReader { proxy in
            // Large text needs to scroll.
            ScrollView {
                VStack(spacing: 0) {
                    SignInFigures(isDone: isDone)
                        .frame(minHeight: 190, maxHeight: .infinity)
                    panel
                }
                .frame(minHeight: proxy.size.height)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(BrickValStyle.Primitive.legoYellow)
        .overlay(alignment: .topLeading) { closeButton }
        .animation(OnboardingMotion.glide(reduceMotion), value: isDone)
        .toolbar(.hidden, for: .navigationBar)
        .interactiveDismissDisabled(isDone)
        .alert("Couldn’t sign in", isPresented: hasProblem) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.problem ?? "")
        }
        .sensoryFeedback(.success, trigger: isDone)
        .task(id: model.session) {
            guard let session = model.session else { return }
            AccessibilityNotification.Announcement(BrickValLocalization.localized("You’re signed in")).post()
            try? await Task.sleep(for: .seconds(1.6))
            finish(session)
            dismiss()
        }
        .onDisappear { task?.cancel() }
    }

    // MARK: Panel

    private var panel: some View {
        ZStack(alignment: .top) {
            if isDone {
                done.transition(change)
            } else {
                start.transition(change)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 26)
        .padding(.bottom, 12)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32, style: .continuous)
                .fill(BrickValStyle.Semantic.canvas)
                // Reaches behind the home bar.
                .padding(.bottom, -600)
        }
    }

    /// The old step is gone before the new one shows, so their words never overlap.
    private var change: AnyTransition {
        .asymmetric(
            insertion: .opacity.animation(.easeOut(duration: 0.2).delay(0.12)),
            removal: .opacity.animation(.easeOut(duration: 0.1))
        )
    }

    private var start: some View {
        VStack(spacing: 0) {
            Text("Sign in to BrickValue")
                .font(.system(.title, design: .rounded, weight: .bold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Then pick your own minifigure.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
            VStack(spacing: 10) {
                providerButton("Continue with Apple", .apple, isMain: true) {
                    Image(systemName: "apple.logo").font(.title3)
                } action: {
                    run { await model.signIn(using: .apple, proof: askApple) }
                }
                providerButton("Continue with Google", .google) {
                    Image("GoogleLogo").resizable().scaledToFit().frame(width: 20, height: 20)
                } action: {
                    run { await model.signIn(using: .google, proof: askGoogle) }
                }
            }
            .padding(.top, 22)
            Text(legal)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .tint(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
        }
    }

    private var done: some View {
        VStack(spacing: 24) {
            Text("You’re signed in")
                .font(.system(.title, design: .rounded, weight: .bold))
                .multilineTextAlignment(.center)
            Image(systemName: "checkmark.circle.fill")
                .resizable()
                .frame(width: 72, height: 72)
                .foregroundStyle(.black, BrickValStyle.Primitive.green500)
                .accessibilityHidden(true)
        }
        .padding(.top, 40)
        .frame(maxWidth: .infinity, minHeight: 232, alignment: .top)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("signIn.done")
    }

    // MARK: Parts

    private func providerButton(
        _ title: LocalizedStringKey,
        _ method: SignInModel.Method,
        isMain: Bool = false,
        @ViewBuilder icon: () -> some View,
        action: @escaping () -> Void
    ) -> some View {
        let isBusy = model.busy == method
        let isDark = colorScheme == .dark
        let ink: Color = isMain == isDark ? .black : .white
        return Button(action: action) {
            HStack(spacing: 10) {
                icon().frame(width: 24).accessibilityHidden(true)
                Text(title)
            }
            .opacity(isBusy ? 0 : 1)
            .overlay { if isBusy { ProgressView().tint(ink) } }
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(ink)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(isMain ? (isDark ? .white : .black) : (isDark ? BrickValStyle.Semantic.surfaceMuted : .white), in: .rect(cornerRadius: 16))
            .overlay {
                if !isMain { RoundedRectangle(cornerRadius: 16).strokeBorder(Color(.systemGray3), lineWidth: 1.5) }
            }
        }
        .buttonStyle(OnboardingPressStyle())
        .disabled(model.busy != nil)
        .accessibilityLabel(title)
        .accessibilityIdentifier("signIn.\(method)")
    }

    @ViewBuilder
    private var closeButton: some View {
        if !isDone {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(OnboardingPalette.brickInk, in: Circle())
            }
            .buttonStyle(OnboardingPressStyle())
            .accessibilityLabel("Close")
            .accessibilityIdentifier("signIn.close")
            .padding(16)
        }
    }

    private var isDone: Bool { model.session != nil }

    private var hasProblem: Binding<Bool> {
        Binding(
            get: { model.problem != nil },
            set: { if !$0 { model.clearProblem() } }
        )
    }

    private var legal: AttributedString {
        let text = BrickValLocalization.localized(
            "By continuing, you agree to our [Terms](\(AppLinks.terms.absoluteString)) and [Privacy Policy](\(AppLinks.privacy.absoluteString))."
        )
        var result = (try? AttributedString(markdown: text)) ?? AttributedString(text)
        for run in result.runs where run.link != nil { result[run.range].underlineStyle = .single }
        return result
    }

    // MARK: Signing in

    private func run(_ work: @escaping () async -> Void) {
        task = Task { await work() }
    }

    private func askApple() async throws -> SignInProof {
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = [.email]
        guard case .appleID(let credential) = try await appleSignIn.performRequest(request),
              let token = credential.identityToken else { throw ASAuthorizationError(.failed) }
        return .apple(idToken: String(decoding: token, as: UTF8.self))
    }

    private func askGoogle() async throws -> SignInProof {
        let google = GoogleSignIn(clientID: googleClientID)
        let reply = try await browser.authenticate(using: google.page, callbackURLScheme: google.callbackScheme)
        return .google(idToken: try await google.idToken(from: reply))
    }
}

/// Three of the app's minifigures look over the panel. The middle one stays at the end.
private struct SignInFigures: View {
    let isDone: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var areUp = false

    var body: some View {
        GeometryReader { proxy in
            let size = min(246, proxy.size.height * 0.64)
            ZStack(alignment: .bottom) {
                Circle()
                    .fill(.white.opacity(0.4))
                    .frame(width: size * 1.06, height: size * 1.06)
                    .offset(y: -size * 0.2)
                figure("AvatarFrankenstein", size: size * 0.8, x: -0.53 * size, delay: 0.16, isUp: !isDone)
                figure("AvatarClassicSpace", size: size * 0.8, x: 0.53 * size, delay: 0.24, isUp: !isDone)
                figure("AvatarClassic", size: size, x: 0, delay: 0, isUp: true)
            }
            .offset(y: 10)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottom)
        }
        .onAppear { areUp = true }
        .accessibilityHidden(true)
    }

    private func figure(_ name: String, size: Double, x: Double, delay: Double, isUp: Bool) -> some View {
        Image(name)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .offset(y: areUp || reduceMotion ? 0 : size * 1.1)
            .opacity(areUp || !reduceMotion ? 1 : 0)
            .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.66).delay(delay), value: areUp)
            // The outer two reach lower, behind the panel's round corners.
            .offset(x: x, y: isUp ? (x == 0 ? 0 : 22) : size * 1.1)
    }
}

#if DEBUG
/// The sign-in screen without a server, for checking its looks: `-showSignInDemo`.
/// Apple and Google open their real sheets. With `-signInDemoFinishes` it signs in by itself.
struct SignInDemoView: View {
    @State private var isPresented = true
    @State private var session: SignInSession?
    @State private var model = SignInModel { _ in SignInSession(token: "demo", userID: "demo", email: "alex@example.com") }

    var body: some View {
        Button { isPresented = true } label: { Text(verbatim: session == nil ? "Signed out" : "Signed in") }
            .accessibilityIdentifier("signInDemo.result")
            .sheet(isPresented: $isPresented) {
                SignInView(googleClientID: "demo.apps.googleusercontent.com", model: model, finish: { session = $0 })
                    .task {
                        guard ProcessInfo.processInfo.arguments.contains("-signInDemoFinishes") else { return }
                        await model.signIn(using: .apple) {
                            try await Task.sleep(for: .seconds(1))
                            return .apple(idToken: "demo")
                        }
                    }
            }
    }
}

#Preview { SignInDemoView() }
#endif
