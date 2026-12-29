import CryptoKit
import Foundation

/// The addresses and replies for signing in to Spotify and liking songs. Nothing here talks to the network.
/// Sign-in uses PKCE, so there is no secret to keep in the app.
public enum SpotifyLibrary {
    public static let callbackScheme = "myisland-spotify"
    /// Has to be entered in Spotify's dashboard exactly like this.
    public static let redirect = "myisland-spotify://callback"
    public static let scopes = "user-library-read user-library-modify"
    public static let tokenURL = URL(string: "https://accounts.spotify.com/api/token")!

    public struct Tokens: Decodable, Equatable, Sendable {
        public let access: String
        /// Left out when the old one stays in use.
        public let refresh: String?
        public let lifetime: TimeInterval

        enum CodingKeys: String, CodingKey {
            case access = "access_token", refresh = "refresh_token", lifetime = "expires_in"
        }
    }

    /// 32 characters, as Spotify writes them.
    public static func isClientID(_ text: String) -> Bool {
        text.count == 32 && text.allSatisfy { $0.isASCII && $0.isHexDigit }
    }

    /// Unguessable text for one sign-in.
    public static func makeSecret() -> String {
        var generator = SystemRandomNumberGenerator()
        return base64URL(Data((0..<48).map { _ in UInt8.random(in: .min ... .max, using: &generator) }))
    }

    public static func challenge(for verifier: String) -> String {
        base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
    }

    public static func signInURL(clientID: String, verifier: String, state: String) -> URL {
        var parts = URLComponents(string: "https://accounts.spotify.com/authorize")!
        parts.queryItems = [("client_id", clientID), ("response_type", "code"), ("redirect_uri", redirect), ("state", state),
                            ("scope", scopes), ("code_challenge_method", "S256"), ("code_challenge", challenge(for: verifier))]
            .map { URLQueryItem(name: $0.0, value: $0.1) }
        return parts.url!
    }

    /// The code in the address Spotify returns to. Nil when it was declined or belongs to another sign-in.
    public static func code(from url: URL, state: String) -> String? {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard url.scheme == callbackScheme, value("state") == state, let code = value("code"), !code.isEmpty else { return nil }
        return code
    }

    public static func form(_ fields: [(String, String)]) -> Data {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return Data(fields.map { "\($0.0)=\($0.1.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")" }.joined(separator: "&").utf8)
    }

    /// Only songs can be liked here, not podcasts or files on this Mac.
    public static func canLike(_ trackID: String) -> Bool { trackID.hasPrefix("spotify:track:") }

    public static func likeURL(_ trackID: String) -> URL { library("", trackID) }
    public static func isLikedURL(_ trackID: String) -> URL { library("/contains", trackID) }

    /// Reads "[true]".
    public static func isLiked(from data: Data) -> Bool? { (try? JSONDecoder().decode([Bool].self, from: data))?.first }

    /// The sign-in is over for good, unlike when the network is down.
    public static func isSignedOut(_ data: Data) -> Bool {
        struct Problem: Decodable { let error: String }
        return (try? JSONDecoder().decode(Problem.self, from: data))?.error == "invalid_grant"
    }

    private static func library(_ path: String, _ trackID: String) -> URL {
        URL(string: "https://api.spotify.com/v1/me/library\(path)")!.appending(queryItems: [URLQueryItem(name: "uris", value: trackID)])
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString().replacing("+", with: "-").replacing("/", with: "_").replacing("=", with: "")
    }
}
