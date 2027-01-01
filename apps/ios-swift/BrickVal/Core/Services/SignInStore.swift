import Foundation
import Observation

/// What proves who someone is.
enum SignInProof: Equatable, Sendable {
    case apple(idToken: String)
    case google(idToken: String)
}

struct SignInSession: Codable, Equatable, Sendable {
    let token: String
    let userID: String
    let email: String
}

/// BrickValue's own sign-in, kept in the Keychain. Clerk keeps its sign-in itself.
@Observable
@MainActor
final class SignInStore {
    private(set) var session: SignInSession?
    @ObservationIgnored private let keychain: KeychainItem

    init(keychain: KeychainItem = KeychainItem(account: "sign-in")) {
        self.keychain = keychain
        session = keychain.read().flatMap { try? JSONDecoder().decode(SignInSession.self, from: $0) }
    }

    /// Saved straight away, so closing the app can't lose it. The app changes over at `begin`.
    func save(_ session: SignInSession) {
        keychain.write(try? JSONEncoder().encode(session))
    }

    func begin(_ session: SignInSession) {
        self.session = session
    }

    func end() {
        keychain.write(nil)
        session = nil
    }
}
