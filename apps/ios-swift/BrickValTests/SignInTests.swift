import AuthenticationServices
import Foundation
import Testing
@testable import BrickVal

/// Signing in on BrickValue's own screen, from the request to the Keychain.
@MainActor
@Suite(.serialized)
final class SignInTests {
    private let account = "SignInTests.\(UUID().uuidString)"
    private let defaults = UserDefaults(suiteName: "SignInTests.\(UUID().uuidString)")!
    private let signedIn = #"{"token":"abc","user":{"id":"user_1","email":"sam@example.com"}}"#

    deinit { KeychainItem(account: account).write(nil) }

    // MARK: The server

    @Test(arguments: [("apple", SignInProof.apple(idToken: "signed")), ("google", .google(idToken: "signed"))])
    func appleAndGoogleSignSomeoneIn(provider: String, proof: SignInProof) async throws {
        let coordinator = coordinator()
        Server.replies = [(200, signedIn), (200, #"{"verified":true,"isPro":false}"#)]

        let session = try await coordinator.signIn(with: proof)
        #expect(session == SignInSession(token: "abc", userID: "user_1", email: "sam@example.com"))
        // The screen says "You're signed in" before the app changes around it.
        #expect(coordinator.signedInUserID == nil)
        coordinator.begin(session)
        #expect(coordinator.signedInUserID == "user_1")
        #expect(coordinator.accountID == "user_1")
        _ = try await coordinator.apiClient.syncSubscription()

        #expect(Server.requests.map(\.path) == ["/api/auth/sign-in/social", "/api/mobile/subscription/sync"])
        #expect(Server.requests[0].body == ["provider": provider, "idToken": ["token": "signed"]] as NSDictionary)
        #expect(Server.requests.map(\.authorization) == [nil, "Bearer abc"])
    }

    /// A stored cookie would keep someone signed in after they sign out, and the server refuses requests that carry one.
    @Test func theServersCookieIsNotKept() async throws {
        let session = Server.session
        Server.headers = ["Set-Cookie": "better-auth.session_token=abc; Path=/"]
        Server.replies = [(200, signedIn), (200, signedIn)]
        let coordinator = coordinator(session: session)
        _ = try await coordinator.signIn(with: .apple(idToken: "signed"))
        _ = try await coordinator.signIn(with: .apple(idToken: "signed"))

        #expect(session.configuration.httpCookieStorage?.cookies?.isEmpty != false)
        #expect(Server.requests[1].cookie == nil)
    }

    // MARK: Staying signed in

    @Test func theSignInSurvivesClosingTheApp() async throws {
        Server.replies = [(200, signedIn)]
        // Closed while the screen still says "You're signed in".
        _ = try await coordinator().signIn(with: .google(idToken: "signed"))

        #expect(coordinator().signedInUserID == "user_1")
    }

    @Test func signingOutForgetsTheAccountAndTellsTheServer() async throws {
        let first = coordinator()
        Server.replies = [(200, signedIn), (200, #"{"success":true}"#)]
        first.begin(try await first.signIn(with: .apple(idToken: "signed")))
        await first.signOut()

        #expect(first.signedInUserID == nil)
        #expect(first.accountID == nil)
        #expect(Server.requests[1].path == "/api/auth/sign-out")
        #expect(Server.requests[1].authorization == "Bearer abc")
        let reopened = coordinator()
        reopened.rememberSignIn()
        #expect(reopened.accountID == nil)
    }

    @Test func signingOutWorksWithoutTheInternet() async throws {
        let coordinator = coordinator()
        Server.replies = [(200, signedIn)]
        coordinator.begin(try await coordinator.signIn(with: .apple(idToken: "signed")))
        await coordinator.signOut()
        #expect(coordinator.accountID == nil)
    }

    /// The old Clerk sign-in ran out, then the person signed in here. Signing out must not bring the old one back.
    @Test func signingOutAlsoForgetsAnOlderSignInThatRanOut() async throws {
        let memory = SignInMemory(defaults: defaults)
        memory.update(userID: "user_old", expiresAt: .now.addingTimeInterval(-60))
        let coordinator = coordinator(memory: memory)
        #expect(coordinator.accountID == "user_old")

        Server.replies = [(200, signedIn), (200, "{}")]
        coordinator.begin(try await coordinator.signIn(with: .apple(idToken: "signed")))
        #expect(coordinator.accountID == "user_1")
        await coordinator.signOut()
        #expect(coordinator.accountID == nil)
    }

    /// Otherwise the server takes a paying member for a guest.
    @Test func aSignInTheServerEndedAsksForANewOneAndKeepsTheCollection() async throws {
        let coordinator = coordinator()
        Server.replies = [(200, signedIn), (401, #"{"error":"authentication_required"}"#), (200, "null")]
        coordinator.begin(try await coordinator.signIn(with: .apple(idToken: "signed")))
        await coordinator.synchronizeServerEntitlement()

        #expect(Server.requests[2].path == "/api/auth/get-session")
        #expect(Server.requests[2].authorization == "Bearer abc")
        #expect(coordinator.signedInUserID == nil)
        #expect(coordinator.accountID == "user_1")
        await coordinator.synchronizeIdentity(userID: nil)
        #expect(coordinator.needsSignInAgain)
        #expect(self.coordinator().signedInUserID == nil)
    }

    /// The last three: a server without Better Auth, one that still knows the sign-in, and no internet for the second question.
    @Test(arguments: [
        [(401, #"{"error":"authentication_unavailable"}"#)],
        [(500, #"{"error":"internal"}"#)],
        [(401, #"{"error":"authentication_required"}"#), (503, #"{"error":"sign_in_unavailable"}"#)],
        [(401, #"{"error":"authentication_required"}"#), (200, #"{"session":{},"user":{"id":"user_1"}}"#)],
        [(401, #"{"error":"authentication_required"}"#)],
    ])
    func anOutageSignsNobodyOut(replies: [(Int, String)]) async throws {
        let coordinator = coordinator()
        Server.replies = [(200, signedIn)] + replies
        coordinator.begin(try await coordinator.signIn(with: .apple(idToken: "signed")))
        await coordinator.synchronizeServerEntitlement()
        #expect(Server.replies.isEmpty)
        #expect(coordinator.signedInUserID == "user_1")
    }

    // MARK: Swapping a Clerk sign-in

    @Test func aClerkSignInIsSwappedWithoutAnyoneNoticing() async {
        let clerk = ClerkStandIn()
        let coordinator = coordinator(clerk: clerk)
        coordinator.rememberSignIn()
        #expect(coordinator.signedInUserID == "user_1")
        Server.replies = [(200, signedIn), (200, #"{"verified":true,"isPro":false}"#)]
        await coordinator.swapClerkSignIn()
        _ = try? await coordinator.apiClient.syncSubscription()

        #expect(Server.requests.map(\.path) == ["/api/auth/swap", "/api/mobile/subscription/sync"])
        #expect(Server.requests.map(\.authorization) == ["Bearer clerk", "Bearer abc"])
        #expect(coordinator.signedInUserID == "user_1")
        #expect(coordinator.signedInEmail == "sam@example.com")
        // Otherwise signing out later would fall back to the old sign-in.
        #expect(clerk.userID == nil)
        #expect(self.coordinator().signedInUserID == "user_1")
    }

    /// Not copied yet, no longer valid, switched off, and no internet.
    @Test(arguments: [
        [(409, #"{"error":"account_not_ready"}"#)],
        [(401, #"{"error":"unauthorized"}"#)],
        [(503, #"{"error":"sign_in_unavailable"}"#)],
        [],
    ])
    func aSwapThatFailsKeepsClerkUntilTheNextLaunch(replies: [(Int, String)]) async {
        let clerk = ClerkStandIn()
        let first = coordinator(clerk: clerk)
        Server.replies = replies
        await first.swapClerkSignIn()
        #expect(Server.requests.map(\.path) == ["/api/auth/swap"])
        #expect(first.signedInUserID == "user_1")
        #expect(first.signedInEmail == nil)
        #expect(clerk.userID == "user_1")

        let next = coordinator(clerk: clerk)
        Server.replies = [(200, signedIn)]
        await next.swapClerkSignIn()
        #expect(next.signedInEmail == "sam@example.com")
    }

    @Test func nothingIsSwappedBeforeTheNewSignInIsSwitchedOn() async {
        let clerk = ClerkStandIn()
        let coordinator = coordinator(clerk: clerk, googleClientID: nil)
        await coordinator.swapClerkSignIn()
        #expect(Server.requests.isEmpty)
        #expect(clerk.userID == "user_1")
    }

    @Test func clerkWithoutATokenKeepsThePersonSignedIn() async {
        let clerk = ClerkStandIn()
        clerk.token = nil
        let coordinator = coordinator(clerk: clerk)
        await coordinator.swapClerkSignIn()
        #expect(Server.requests.isEmpty)
        #expect(coordinator.signedInUserID == "user_1")
    }

    @Test func signingOutWhileTheSwapIsOnItsWayWins() async {
        let clerk = ClerkStandIn()
        let coordinator = coordinator(clerk: clerk)
        Server.replies = [(200, signedIn)]
        Server.beforeReply = { DispatchQueue.main.sync { MainActor.assumeIsolated { clerk.userID = nil } } }
        await coordinator.swapClerkSignIn()
        #expect(Server.requests.count == 1)
        #expect(coordinator.signedInUserID == nil)
        #expect(self.coordinator().signedInUserID == nil)
    }

    /// Clerk couldn't be reached after the swap, so it is still signed in underneath.
    @Test func clerkIsSignedOutLaterWhenItCouldNotBeReached() async {
        let clerk = ClerkStandIn()
        clerk.canSignOut = false
        let first = coordinator(clerk: clerk)
        Server.replies = [(200, signedIn)]
        await first.swapClerkSignIn()
        #expect(clerk.userID == "user_1")

        clerk.canSignOut = true
        let next = coordinator(clerk: clerk)
        await next.swapClerkSignIn()
        #expect(Server.requests.isEmpty)
        #expect(clerk.userID == nil)
        #expect(next.signedInUserID == "user_1")
    }

    @Test func signingOutAfterASwapAlsoSignsOutOfClerk() async {
        let clerk = ClerkStandIn()
        clerk.canSignOut = false
        let coordinator = coordinator(clerk: clerk)
        Server.replies = [(200, signedIn), (200, "{}")]
        await coordinator.swapClerkSignIn()
        #expect(coordinator.signedInEmail == "sam@example.com")
        clerk.canSignOut = true
        await coordinator.signOut()
        #expect(coordinator.signedInUserID == nil)
        #expect(coordinator.accountID == nil)
    }

    /// They already had an account when they signed up again in an old version, so the server answers with that one.
    @Test func aCollectionMovesAlongToTheAccountItWasJoinedTo() async throws {
        let (old, joined) = ("user_\(UUID().uuidString)", "user_\(UUID().uuidString)")
        let saved = CollectionItem(setNumber: "75192", itemType: .set, name: "Falcon", theme: "Star Wars")
        try await CollectionRepository(accountID: old).replace(with: [saved])
        let clerk = ClerkStandIn()
        clerk.userID = old
        let coordinator = coordinator(clerk: clerk)
        Server.replies = [(200, signedIn.replacingOccurrences(of: "user_1", with: joined))]
        await coordinator.swapClerkSignIn()

        #expect(coordinator.accountID == joined)
        #expect(try await CollectionRepository(accountID: joined).load().map(\.id) == [saved.id])
        #expect(try await CollectionRepository(accountID: old).load().isEmpty)
        try await CollectionRepository(accountID: joined).removeAll()
    }

    // MARK: Deleting the account

    @Test(arguments: [(#"[{"providerId":"google"},{"providerId":"apple"}]"#, true), (#"[{"providerId":"google"}]"#, false), ("[]", false)])
    func theServerSaysWhoUsesApple(reply: String, expected: Bool) async throws {
        let coordinator = coordinator()
        Server.replies = [(200, signedIn), (200, reply)]
        coordinator.begin(try await coordinator.signIn(with: .apple(idToken: "signed")))

        #expect(try await coordinator.usesApple() == expected)
        #expect(Server.requests[1].path == "/api/auth/list-accounts")
        #expect(Server.requests[1].authorization == "Bearer abc")
    }

    /// Clerk's sign-ins are deleted the way they always were.
    @Test func nobodyOnClerkIsSentToApple() async throws {
        let coordinator = coordinator(clerk: ClerkStandIn())
        #expect(try await coordinator.usesApple() == false)
        #expect(Server.requests.isEmpty)
    }

    @Test func applesCodeGoesAlongWithTheDeletion() async throws {
        let client = coordinator().apiClient
        Server.replies = [(200, #"{"ok":true}"#), (200, #"{"ok":true}"#)]
        try await client.deleteAccount("code")
        try await client.deleteAccount(nil)

        #expect(Server.requests.map(\.path) == ["/api/delete-account", "/api/delete-account"])
        #expect(Server.requests[0].body == ["appleCode": "code"])
        #expect(Server.requests[1].body == [:])
    }

    @Test func anAccountWithoutAppleIsDeletedAfterOneQuestion() async {
        let deletion = Deletion()
        await deletion.model.start(usesApple: { false })
        #expect(deletion.model.question == .delete)
        #expect(deletion.codes.isEmpty)
        await deletion.sayYes()

        #expect(deletion.codes == [nil])
        #expect(deletion.timesAppleWasAsked == 0)
        #expect(deletion.model.question == nil)
        #expect(deletion.model.problem == nil)
    }

    @Test func appleConfirmsBeforeItsAccountIsDeleted() async {
        let deletion = Deletion()
        await deletion.model.start(usesApple: { true })
        #expect(deletion.model.question == .deleteWithApple)
        #expect(deletion.timesAppleWasAsked == 0)
        await deletion.sayYes()

        #expect(deletion.codes == ["code"])
        #expect(deletion.model.question == nil)
    }

    /// Closing Apple's sheet may mean "stop", so nothing is deleted. Someone who can't use Apple here can still go on.
    @Test(arguments: [ASAuthorizationError(.canceled), ASAuthorizationError(.unknown)])
    func withoutApplesAnswerTheyAreAskedAgain(failure: ASAuthorizationError) async {
        let deletion = Deletion()
        deletion.appleFailure = failure
        await deletion.model.start(usesApple: { true })
        await deletion.sayYes()
        #expect(deletion.codes.isEmpty)
        #expect(deletion.model.question == .deleteWithoutApple)
        #expect(deletion.model.problem == nil)

        await deletion.sayYes()
        #expect(deletion.codes == [nil])
        #expect(deletion.timesAppleWasAsked == 1)
        #expect(deletion.model.question == nil)
    }

    @Test func aCodeAppleRefusedAsksAgainToo() async {
        let deletion = Deletion()
        deletion.failure = APIError(endpoint: "delete account", statusCode: 502, code: "apple_not_confirmed", serverMessage: nil)
        await deletion.model.start(usesApple: { true })
        await deletion.sayYes()
        #expect(deletion.model.question == .deleteWithoutApple)
        #expect(deletion.model.problem == nil)
    }

    @Test func aFailedDeletionIsExplained() async {
        let deletion = Deletion()
        await deletion.model.start(usesApple: { throw URLError(.notConnectedToInternet) })
        #expect(deletion.model.question == nil)
        #expect(deletion.model.problem == URLError(.notConnectedToInternet).localizedDescription)

        let failure = APIError(endpoint: "delete account", statusCode: 503, code: "account_deletion_failed", serverMessage: nil)
        deletion.failure = failure
        await deletion.model.start(usesApple: { false })
        #expect(deletion.model.problem == nil)
        await deletion.sayYes()
        #expect(deletion.model.question == nil)
        #expect(deletion.model.problem == failure.localizedDescription)
        #expect(!deletion.model.isBusy)
    }

    // MARK: Google

    @Test func googlesPageOpensForThisApp() throws {
        let google = GoogleSignIn(clientID: "123-abc.apps.googleusercontent.com")
        let page = try #require(URLComponents(url: google.page, resolvingAgainstBaseURL: false))
        let query = Dictionary(uniqueKeysWithValues: (page.queryItems ?? []).map { ($0.name, $0.value) })

        #expect(google.callbackScheme == "com.googleusercontent.apps.123-abc")
        #expect(page.host == "accounts.google.com")
        #expect(query["client_id"] == "123-abc.apps.googleusercontent.com")
        #expect(query["redirect_uri"] == "com.googleusercontent.apps.123-abc:/oauth2redirect")
        #expect(query["scope"] == "openid email")
        // Picking the wrong Google account would open a second, empty BrickValue account.
        #expect(query["prompt"] == "select_account")
        #expect(query["code_challenge_method"] == "S256")
        #expect(query["code_challenge"]??.count == 43)
        #expect(GoogleSignIn(clientID: "123-abc.apps.googleusercontent.com").page != google.page)
    }

    /// The example from the PKCE standard, RFC 7636.
    @Test func googlesOneTimeKeyIsScrambledTheStandardWay() {
        #expect(GoogleSignIn.challenge(for: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk") == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
    }

    @Test func googlesReplyIsExchangedForASignedToken() async throws {
        let google = GoogleSignIn(clientID: "123-abc.apps.googleusercontent.com")
        Server.requests = []
        Server.replies = [(200, #"{"id_token":"signed","access_token":"other"}"#)]
        let callback = try #require(URL(string: "com.googleusercontent.apps.123-abc:/oauth2redirect?code=4%2F0Ab&scope=email"))

        #expect(try await google.idToken(from: callback, session: Server.session) == "signed")
        let form = try #require(URLComponents(string: "?" + Server.requests[0].text)?.queryItems)
        #expect(Server.requests[0].host == "oauth2.googleapis.com")
        #expect(form.first { $0.name == "code" }?.value == "4/0Ab")
        #expect(form.first { $0.name == "grant_type" }?.value == "authorization_code")
        let key = try #require(form.first { $0.name == "code_verifier" }?.value)
        #expect(google.page.absoluteString.contains(GoogleSignIn.challenge(for: key)))
    }

    @Test func tappingCancelOnGooglesPageIsNotAnError() async throws {
        let google = GoogleSignIn(clientID: "123-abc.apps.googleusercontent.com")
        let callback = try #require(URL(string: "com.googleusercontent.apps.123-abc:/oauth2redirect?error=access_denied"))
        await #expect { _ = try await google.idToken(from: callback, session: Server.session) } throws: { $0.isSignInCancellation }
    }

    // MARK: The screen's steps

    @Test func signingInFinishesTheScreen() async {
        let steps = Steps()
        steps.failure = URLError(.notConnectedToInternet)
        await steps.model.signIn(using: .apple) { .apple(idToken: "signed") }
        #expect(steps.model.problem == BrickValLocalization.localized("Sign-in didn’t complete. Check your connection and try again."))
        #expect(steps.model.session == nil)

        steps.failure = nil
        await steps.model.signIn(using: .apple) { .apple(idToken: "signed") }
        #expect(steps.proofs == [.apple(idToken: "signed"), .apple(idToken: "signed")])
        #expect(steps.model.problem == nil)
        #expect(steps.model.session?.userID == "user_1")
    }

    @Test func cancellingAppleOrGoogleSaysNothing() async {
        let model = Steps().model
        for error in [ASAuthorizationError(.canceled), ASWebAuthenticationSessionError(.canceledLogin), CancellationError(), URLError(.cancelled)] as [Error] {
            await model.signIn(using: .apple) { throw error }
            #expect(model.problem == nil)
            #expect(model.busy == nil)
        }
        await model.signIn(using: .apple) { throw ASAuthorizationError(.failed) }
        #expect(model.problem == BrickValLocalization.localized("Sign-in didn’t complete. Check your connection and try again."))
    }

    /// The server's own words for a refused token are "Please sign in and try again.", which helps nobody here.
    @Test func aRefusedAppleOrGoogleSignInIsExplained() async {
        let steps = Steps()
        steps.failure = APIError(endpoint: "sign-in", statusCode: 401, code: "INVALID_TOKEN", serverMessage: nil)
        await steps.model.signIn(using: .google) { .google(idToken: "signed") }
        #expect(steps.model.problem == BrickValLocalization.localized("Sign-in didn’t complete. Check your connection and try again."))
    }

    // MARK: Helpers

    private func coordinator(
        session: URLSession = Server.session, memory: SignInMemory? = nil,
        clerk: ClerkStandIn? = nil, googleClientID: String? = "123-abc.apps.googleusercontent.com"
    ) -> AppSDKCoordinator {
        Server.requests = []
        return AppSDKCoordinator(
            entitlementStore: EntitlementStore(defaults: defaults),
            purchaseServicesEnabled: false,
            signInMemory: memory ?? SignInMemory(defaults: defaults),
            signInStore: SignInStore(keychain: KeychainItem(account: account)),
            signedPurchase: { nil },
            clerkSignIn: clerk?.signIn,
            googleClientID: googleClientID,
            urlSession: session
        )
    }

    /// Stands in for someone who signed in with Clerk.
    @MainActor
    private final class ClerkStandIn {
        var userID: String? = "user_1"
        var token: String? = "clerk"
        var canSignOut = true
        var signIn: ClerkSignIn {
            ClerkSignIn(userID: { self.userID }, token: { self.token }, signOut: { if self.canSignOut { self.userID = nil } })
        }
    }

    /// Stands in for Apple's sheet and the server while an account is deleted.
    @MainActor
    private final class Deletion {
        let model = AccountDeletionModel()
        var codes: [String?] = []
        var timesAppleWasAsked = 0
        var appleFailure: Error?
        var failure: Error?

        /// The dialog closes when it is answered.
        func sayYes() async {
            guard let question = model.question else { return }
            model.question = nil
            await model.confirm(question, askApple: {
                timesAppleWasAsked += 1
                if let appleFailure { throw appleFailure }
                return "code"
            }, delete: { code in
                codes.append(code)
                if let failure { throw failure }
            })
        }
    }

    /// Stands in for the server behind the screen.
    @MainActor
    private final class Steps {
        var proofs: [SignInProof] = []
        var failure: Error?
        private(set) lazy var model = SignInModel(
            signIn: { [unowned self] in
                proofs.append($0)
                if let failure { throw failure }
                return SignInSession(token: "abc", userID: "user_1", email: "sam@example.com")
            }
        )
    }
}

/// Answers requests on this iPhone, so tests never reach a real server.
private final class Server: URLProtocol, @unchecked Sendable {
    struct Received {
        let host: String?
        let path: String
        let authorization: String?
        let cookie: String?
        let text: String
        var body: NSDictionary? { (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? NSDictionary }
    }

    nonisolated(unsafe) static var requests: [Received] = []
    nonisolated(unsafe) static var replies: [(Int, String)] = []
    nonisolated(unsafe) static var headers: [String: String] = [:]
    nonisolated(unsafe) static var beforeReply: (() -> Void)?

    static var session: URLSession {
        headers = [:]
        beforeReply = nil
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [Server.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var data = request.httpBody ?? Data()
        if let stream = request.httpBodyStream {
            stream.open()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while case let count = stream.read(&buffer, maxLength: buffer.count), count > 0 { data.append(contentsOf: buffer[..<count]) }
            stream.close()
        }
        Self.requests.append(Received(
            host: request.url?.host(), path: request.url?.path() ?? "",
            authorization: request.value(forHTTPHeaderField: "Authorization"),
            cookie: request.value(forHTTPHeaderField: "Cookie"), text: String(decoding: data, as: UTF8.self)
        ))
        Self.beforeReply?()
        guard !Self.replies.isEmpty, let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        let (status, text) = Self.replies.removeFirst()
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: Self.headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(text.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
