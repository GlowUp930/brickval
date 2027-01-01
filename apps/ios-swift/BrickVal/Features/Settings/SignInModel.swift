import AuthenticationServices
import Observation

/// Signing in with Apple or Google: waiting for an answer, then done or what went wrong.
@Observable
@MainActor
final class SignInModel {
    enum Method { case apple, google }

    private(set) var busy: Method?
    private(set) var problem: String?
    /// Set once someone is signed in.
    private(set) var session: SignInSession?

    @ObservationIgnored private let requestSignIn: @MainActor (SignInProof) async throws -> SignInSession

    init(signIn: @escaping @MainActor (SignInProof) async throws -> SignInSession) {
        requestSignIn = signIn
    }

    func clearProblem() {
        problem = nil
    }

    func signIn(using method: Method, proof: () async throws -> SignInProof) async {
        guard busy == nil else { return }
        busy = method
        problem = nil
        defer { busy = nil }
        do {
            session = try await requestSignIn(try await proof())
        } catch where error.isSignInCancellation {
            return
        } catch let error as APIError where error.statusCode != 401 {
            problem = error.localizedDescription
        } catch {
            problem = BrickValLocalization.localized("Sign-in didn’t complete. Check your connection and try again.")
        }
    }
}

extension Error {
    /// The person closed Apple's sheet, Google's page or the sign-in screen.
    var isSignInCancellation: Bool {
        self is CancellationError
            || (self as? URLError)?.code == .cancelled
            || (self as? ASAuthorizationError)?.code == .canceled
            || (self as? ASWebAuthenticationSessionError)?.code == .canceledLogin
    }
}
