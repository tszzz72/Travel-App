import Foundation
import AuthenticationServices
import CryptoKit
import UIKit

enum GoogleAuthError: LocalizedError {
    case missingClientID
    case invalidClientIDFormat
    case cancelled
    case missingAuthCode
    case tokenExchangeFailed(String)
    case profileFetchFailed(String)

    var errorDescription: String? {
        switch self {
        case .missingClientID:
            return "Please paste your free Google iOS OAuth Client ID first (takes 1 minute, $0 cost, no credit card needed)."
        case .invalidClientIDFormat:
            return "Google iOS Client ID should end with '.apps.googleusercontent.com'."
        case .cancelled:
            return "Google Sign-In was cancelled."
        case .missingAuthCode:
            return "Did not receive authorization code from Google."
        case .tokenExchangeFailed(let msg):
            return "Google token exchange failed: \(msg)"
        case .profileFetchFailed(let msg):
            return "Could not load Google profile: \(msg)"
        }
    }
}

@MainActor
final class GoogleAuthService: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let shared = GoogleAuthService()

    /// Official free WanderCraft iOS OAuth 2.0 Client ID (`com.tszwaihui.wandercraft.travel`)
    static let builtInClientID = "744206189038-q12blqtkemkd9k5ktoe87g07ivi6gvor.apps.googleusercontent.com"

    private var activeSession: ASWebAuthenticationSession?

    /// Extracts `(fullClientID, reversedCallbackScheme)` from either format (falling back to builtInClientID)
    static func parseClientID(_ raw: String) throws -> (clientID: String, scheme: String) {
        let candidate = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmed = candidate.isEmpty ? builtInClientID : candidate

        let suffix = ".apps.googleusercontent.com"
        let prefixRev = "com.googleusercontent.apps."

        if trimmed.hasSuffix(suffix) {
            let uniquePart = String(trimmed.dropLast(suffix.count))
            guard !uniquePart.isEmpty else { throw GoogleAuthError.invalidClientIDFormat }
            return (trimmed, "\(prefixRev)\(uniquePart)")
        } else if trimmed.hasPrefix(prefixRev) {
            let uniquePart = String(trimmed.dropFirst(prefixRev.count))
            guard !uniquePart.isEmpty else { throw GoogleAuthError.invalidClientIDFormat }
            return ("\(uniquePart)\(suffix)", trimmed)
        } else {
            throw GoogleAuthError.invalidClientIDFormat
        }
    }

    // MARK: - Native iOS Sign in with Google (OAuth 2.0 + PKCE, $0 Free, Zero External SDKs!)

    func signInWithGoogle(rawClientID: String) async throws -> GoogleUserProfile {
        let parsed = try Self.parseClientID(rawClientID)
        let verifier = Self.generateCodeVerifier()
        let challenge = Self.codeChallenge(for: verifier)
        let redirectURI = "\(parsed.scheme):/oauth2redirect/google"

        var authComps = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        authComps.queryItems = [
            URLQueryItem(name: "client_id", value: parsed.clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: "openid email profile"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "prompt", value: "select_account")
        ]

        guard let authURL = authComps.url else {
            throw GoogleAuthError.invalidClientIDFormat
        }

        // 1. Present native in-app ASWebAuthenticationSession
        let callbackURL: URL = try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(
                url: authURL,
                callbackURLScheme: parsed.scheme
            ) { url, error in
                if let error = error as? ASWebAuthenticationSessionError,
                   error.code == .canceledLogin {
                    continuation.resume(throwing: GoogleAuthError.cancelled)
                    return
                }
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let url else {
                    continuation.resume(throwing: GoogleAuthError.missingAuthCode)
                    return
                }
                continuation.resume(returning: url)
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            self.activeSession = session
            session.start()
        }
        self.activeSession = nil

        // 2. Extract authorization `code`
        guard let cbComps = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false),
              let authCode = cbComps.queryItems?.first(where: { $0.name == "code" })?.value,
              !authCode.isEmpty else {
            throw GoogleAuthError.missingAuthCode
        }

        // 3. Exchange `code` + PKCE `code_verifier` for tokens at oauth2.googleapis.com/token
        let tokens = try await exchangeCodeForTokens(
            code: authCode,
            clientID: parsed.clientID,
            redirectURI: redirectURI,
            codeVerifier: verifier
        )

        // 4. Fetch verified Google User Profile
        return try await fetchGoogleUserInfo(
            accessToken: tokens.accessToken,
            refreshToken: tokens.refreshToken
        )
    }

    private func exchangeCodeForTokens(
        code: String,
        clientID: String,
        redirectURI: String,
        codeVerifier: String
    ) async throws -> (accessToken: String, refreshToken: String?) {
        let tokenURL = URL(string: "https://oauth2.googleapis.com/token")!
        var req = URLRequest(url: tokenURL)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 20

        var form = URLComponents()
        form.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "code_verifier", value: codeVerifier),
            URLQueryItem(name: "grant_type", value: "authorization_code"),
            URLQueryItem(name: "redirect_uri", value: redirectURI)
        ]
        req.httpBody = form.percentEncodedQuery?.data(using: .utf8)

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "HTTP Error"
            throw GoogleAuthError.tokenExchangeFailed(String(body.prefix(160)))
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let accessToken = json["access_token"] as? String else {
            throw GoogleAuthError.tokenExchangeFailed("Missing access_token")
        }
        let refreshToken = json["refresh_token"] as? String
        return (accessToken, refreshToken)
    }

    private func fetchGoogleUserInfo(
        accessToken: String,
        refreshToken: String?
    ) async throws -> GoogleUserProfile {
        let infoURL = URL(string: "https://www.googleapis.com/oauth2/v3/userinfo")!
        var req = URLRequest(url: infoURL)
        req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        req.timeoutInterval = 15

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw GoogleAuthError.profileFetchFailed("Invalid userinfo response")
        }

        let sub = (json["sub"] as? String) ?? UUID().uuidString
        let email = (json["email"] as? String) ?? ""
        let name = (json["name"] as? String) ?? email.components(separatedBy: "@").first ?? "Traveler"
        let picture = json["picture"] as? String

        return GoogleUserProfile(
            id: sub,
            name: name,
            email: email,
            pictureURL: picture,
            accessToken: accessToken,
            refreshToken: refreshToken,
            signedInAt: Date()
        )
    }

    // MARK: - PKCE S256 Helpers

    private static func generateCodeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return base64URLEncode(Data(bytes))
    }

    private static func codeChallenge(for verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return base64URLEncode(Data(digest))
    }

    private static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    // MARK: - ASWebAuthenticationPresentationContextProviding

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        if let keyWindow = scenes.flatMap(\.windows).first(where: \.isKeyWindow) {
            return keyWindow
        }
        if let firstScene = scenes.first {
            return ASPresentationAnchor(windowScene: firstScene)
        }
        return ASPresentationAnchor()
    }
}
