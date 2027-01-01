import ClerkKit

/// The sign-in someone may still have from Clerk, until the app swaps it for its own.
struct ClerkSignIn: Sendable {
    let userID: @MainActor @Sendable () -> String?
    let token: @MainActor @Sendable () async throws -> String?
    let signOut: @MainActor @Sendable () async -> Void
}

extension ClerkSignIn {
    init(_ clerk: Clerk) {
        self.init(
            userID: { clerk.user?.id },
            token: { try await clerk.session?.getToken() },
            signOut: { try? await clerk.auth.signOut() }
        )
    }
}
