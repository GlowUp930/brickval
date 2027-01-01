import Foundation
import Testing
@testable import BrickVal

@MainActor
struct SignInMemoryTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private var end: Date { start.addingTimeInterval(7 * 24 * 60 * 60) }

    @Test func aSignInThatRanOutKeepsTheAccount() {
        let clock = Clock(start)
        let memory = SignInMemory(defaults: freshDefaults(), now: { clock.now })
        memory.update(userID: "user_1", expiresAt: end)
        #expect(memory.expiredUserID == nil)

        clock.now = end
        memory.update(userID: nil, expiresAt: nil)

        #expect(memory.expiredUserID == "user_1")
    }

    /// Signing out must hide the account's Pro and collection, now and after the sign-in would have ended.
    @Test func choosingToSignOutForgetsTheAccount() {
        let clock = Clock(start)
        let memory = SignInMemory(defaults: freshDefaults(), now: { clock.now })
        memory.update(userID: "user_1", expiresAt: end)

        clock.now = end.addingTimeInterval(-60)
        #expect(memory.expiredUserID == nil)
        memory.update(userID: nil, expiresAt: nil)

        clock.now = end.addingTimeInterval(60)
        #expect(memory.expiredUserID == nil)
    }

    @Test func theAccountIsStillKnownAfterReopeningTheApp() {
        let clock = Clock(start)
        let defaults = freshDefaults()
        SignInMemory(defaults: defaults, now: { clock.now }).update(userID: "user_1", expiresAt: end)

        clock.now = end.addingTimeInterval(24 * 60 * 60)
        let reopened = SignInMemory(defaults: defaults, now: { clock.now })
        reopened.update(userID: nil, expiresAt: nil)

        #expect(reopened.expiredUserID == "user_1")
    }

    @Test func signingInAgainStartsANewPeriod() {
        let clock = Clock(start)
        let memory = SignInMemory(defaults: freshDefaults(), now: { clock.now })
        memory.update(userID: "user_1", expiresAt: end)
        clock.now = end
        memory.update(userID: nil, expiresAt: nil)

        memory.update(userID: "user_2", expiresAt: end.addingTimeInterval(7 * 24 * 60 * 60))
        #expect(memory.expiredUserID == nil)
        memory.update(userID: nil, expiresAt: nil)
        #expect(memory.expiredUserID == nil)
    }

    @Test func theCoordinatorKeepsTheAccountOnlyWhenTheSignInRanOut() async {
        let clock = Clock(start)
        let coordinator = coordinator(clock: clock, purchase: nil)
        #expect(coordinator.accountID == nil)
        #expect(!coordinator.needsSignInAgain)

        clock.now = end
        await coordinator.synchronizeIdentity(userID: nil)
        #expect(coordinator.accountID == "user_1")
        #expect(coordinator.needsSignInAgain)
    }

    /// The purchase on this iPhone already proves Pro to the server.
    @Test func aBuyerWhoseSignInRanOutIsNotAskedToSignIn() async {
        let clock = Clock(start)
        let coordinator = coordinator(clock: clock, purchase: "signed by Apple")

        clock.now = end
        await coordinator.synchronizeIdentity(userID: nil)
        #expect(coordinator.accountID == "user_1")
        #expect(!coordinator.needsSignInAgain)
    }

    private func coordinator(clock: Clock, purchase: String?) -> AppSDKCoordinator {
        let memory = SignInMemory(defaults: freshDefaults(), now: { clock.now })
        memory.update(userID: "user_1", expiresAt: end)
        return AppSDKCoordinator(
            entitlementStore: EntitlementStore(defaults: freshDefaults()),
            purchaseServicesEnabled: false,
            signInMemory: memory,
            // Nobody, whoever is signed in on this simulator.
            signInStore: SignInStore(keychain: KeychainItem(account: "SignInMemoryTests.\(UUID().uuidString)")),
            signedPurchase: { purchase }
        )
    }

    @Test func aRequestWithoutASignInAsksForOneInsteadOfReachingTheServer() async {
        let api = BrickValAPIClient.live(authorization: { throw APIError.signInAgain })
        await #expect {
            _ = try await api.lookup("75192", .set, nil)
        } throws: { error in
            (error as? APIError)?.statusCode == 401
                && error.localizedDescription == BrickValLocalization.localized("Please sign in and try again.")
        }
    }

    private final class Clock {
        var now: Date
        init(_ now: Date) { self.now = now }
    }

    private func freshDefaults() -> UserDefaults {
        let suite = "SignInMemoryTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }
}
