import CryptoKit
import Foundation

/// Google's sign-in page, for a secure browser window. An app can't keep a password of its own,
/// so a one-time key proves that Google's reply belongs to this request (PKCE).
struct GoogleSignIn {
    let clientID: String
    private let key = Data(SymmetricKey(size: .bits256).withUnsafeBytes(Array.init)).base64URL

    /// Google sends people back to the client ID written backwards.
    var callbackScheme: String { clientID.split(separator: ".").reversed().joined(separator: ".") }
    private var callback: String { "\(callbackScheme):/oauth2redirect" }

    var page: URL {
        URL(string: "https://accounts.google.com/o/oauth2/v2/auth")!.appending(queryItems: [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: callback),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: "openid email"),
            URLQueryItem(name: "prompt", value: "select_account"),
            URLQueryItem(name: "code_challenge", value: Self.challenge(for: key)),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
        ])
    }

    /// Swaps Google's reply for a token signed by Google, which our server checks.
    func idToken(from reply: URL, session: URLSession = .shared) async throws -> String {
        let items = URLComponents(url: reply, resolvingAgainstBaseURL: false)?.queryItems
        guard let code = items?.first(where: { $0.name == "code" })?.value else { throw CancellationError() }
        var form = URLComponents()
        form.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "code_verifier", value: key),
            URLQueryItem(name: "grant_type", value: "authorization_code"),
            URLQueryItem(name: "redirect_uri", value: callback),
        ]
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = form.percentEncodedQuery.map { Data($0.utf8) }
        struct Reply: Decodable { let id_token: String }
        return try JSONDecoder().decode(Reply.self, from: await session.data(for: request).0).id_token
    }

    static func challenge(for key: String) -> String {
        Data(SHA256.hash(data: Data(key.utf8))).base64URL
    }
}

private extension Data {
    var base64URL: String {
        base64EncodedString().replacing("+", with: "-").replacing("/", with: "_").replacing("=", with: "")
    }
}
