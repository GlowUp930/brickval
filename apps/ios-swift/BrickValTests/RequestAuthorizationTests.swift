import Foundation
import Testing
@testable import BrickVal

struct RequestAuthorizationTests {
    @Test func aSignedInPersonIsIdentifiedByTheirAccount() async throws {
        let header = try await RequestAuthorization.header(
            token: { "clerk" }, purchase: { "apple" }, signInRanOut: { false }
        )
        #expect(header == "Bearer clerk")
    }

    /// Buying Pro is enough. No account needed.
    @Test func aSignedOutBuyerIsIdentifiedByTheirPurchase() async throws {
        let header = try await RequestAuthorization.header(
            token: { nil }, purchase: { "apple" }, signInRanOut: { false }
        )
        #expect(header == "StoreKit apple")
    }

    @Test func aBuyerWhoseSignInRanOutKeepsScanning() async throws {
        let header = try await RequestAuthorization.header(
            token: { nil }, purchase: { "apple" }, signInRanOut: { true }
        )
        #expect(header == "StoreKit apple")
    }

    /// Without this, the server takes a Pro member for a guest and offers them Pro.
    @Test func proBoughtElsewhereStillNeedsTheSignIn() async {
        await #expect {
            _ = try await RequestAuthorization.header(token: { nil }, purchase: { nil }, signInRanOut: { true })
        } throws: { ($0 as? APIError)?.statusCode == 401 }
    }

    @Test func aGuestSendsNothing() async throws {
        let header = try await RequestAuthorization.header(
            token: { nil }, purchase: { nil }, signInRanOut: { false }
        )
        #expect(header == nil)
    }
}
