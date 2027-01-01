import Foundation
import Observation

/// Remembers who was signed in and when that sign-in ends. It lets the app tell a sign-in
/// that ran out, which keeps the person's Pro and collection, from someone signing out.
@Observable
@MainActor
final class SignInMemory {
    private var userID: String?
    private var expiresAt: Date?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> Date

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = { .now }) {
        self.defaults = defaults
        self.now = now
        userID = defaults.string(forKey: Keys.userID)
        expiresAt = userID == nil ? nil : Date(timeIntervalSince1970: defaults.double(forKey: Keys.expiresAt))
    }

    /// The person whose sign-in ran out, until someone signs in again.
    var expiredUserID: String? {
        guard let expiresAt, expiresAt <= now() else { return nil }
        return userID
    }

    /// Call with every change to the sign-in, including `nil` when nobody is signed in.
    func update(userID: String?, expiresAt: Date?) {
        // Nobody is signed in because the last sign-in ran out. Keep it.
        if userID == nil, expiredUserID != nil { return }
        self.userID = userID
        self.expiresAt = expiresAt
        defaults.set(userID, forKey: Keys.userID)
        defaults.set(expiresAt?.timeIntervalSince1970, forKey: Keys.expiresAt)
    }

    private enum Keys {
        static let userID = "brickvalue_last_sign_in_user"
        static let expiresAt = "brickvalue_last_sign_in_expires"
    }
}
