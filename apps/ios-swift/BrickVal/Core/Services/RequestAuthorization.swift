import StoreKit

/// Tells the server who is asking: the signed-in account, or else the Pro purchase on this iPhone.
enum RequestAuthorization {
    static func header(
        token: @Sendable () async -> String?,
        purchase: @Sendable () async -> String?,
        signInRanOut: @Sendable () async -> Bool
    ) async throws -> String? {
        if let token = await token() { return "Bearer \(token)" }
        if let purchase = await purchase() { return "StoreKit \(purchase)" }
        // Without this, the server takes a Pro member for a guest and offers them Pro.
        if await signInRanOut() { throw APIError.signInAgain }
        return nil
    }

    /// Apple's signed record of the active subscription. The server checks the signature itself.
    static func signedPurchase() async -> String? {
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result, transaction.productType == .autoRenewable {
                return result.jwsRepresentation
            }
        }
        return nil
    }
}
