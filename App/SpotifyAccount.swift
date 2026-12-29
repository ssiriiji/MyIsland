import AppKit
import AuthenticationServices
import IslandCore
import Observation
import Security

/// The user's own Spotify sign-in, only for liking songs, which Spotify's scripts can't do.
/// The refresh token is in the keychain. The short-lived one stays in memory.
@Observable
final class SpotifyAccount {
    static let shared = SpotifyAccount()

    private(set) var isConnected: Bool
    private(set) var isConnecting = false
    private(set) var problem: String?
    @ObservationIgnored var onChange: () -> Void = {}

    @ObservationIgnored private var access: (token: String, until: Date)?
    @ObservationIgnored private var renewal: Task<String?, Never>?
    @ObservationIgnored private var session: ASWebAuthenticationSession?
    @ObservationIgnored private let anchor = Anchor()
    /// Keeps no cookies or cache.
    @ObservationIgnored private let network = URLSession(configuration: .ephemeral)

    private init() { isConnected = UserDefaults.standard.bool(forKey: SettingsKey.spotifyConnected) }

    private var clientID: String { UserDefaults.standard.string(forKey: SettingsKey.spotifyClientID) ?? "" }

    // MARK: Signing in

    func connect() {
        guard !isConnecting, SpotifyLibrary.isClientID(clientID) else { return }
        (isConnecting, problem) = (true, nil)
        Task {
            await signIn()
            isConnecting = false
        }
    }

    func disconnect() {
        forget()
        problem = nil
    }

    private func signIn() async {
        let verifier = SpotifyLibrary.makeSecret(), state = SpotifyLibrary.makeSecret(), clientID = clientID
        let url = SpotifyLibrary.signInURL(clientID: clientID, verifier: verifier, state: state)
        let answer: URL? = await withCheckedContinuation { continuation in
            let session = ASWebAuthenticationSession(url: url, callback: .customScheme(SpotifyLibrary.callbackScheme)) { @Sendable url, _ in
                continuation.resume(returning: url)
            }
            session.presentationContextProvider = anchor
            self.session = session
            if !session.start() { problem = "เปิดหน้าลงชื่อเข้าใช้ไม่ได้" }
        }
        session = nil
        guard let answer else { return } // Closed by the user.
        guard let code = SpotifyLibrary.code(from: answer, state: state) else { return problem = "Spotify ไม่อนุญาตการเชื่อมต่อ" }
        let (tokens, _) = await tokens([("grant_type", "authorization_code"), ("code", code), ("redirect_uri", SpotifyLibrary.redirect),
                                        ("client_id", clientID), ("code_verifier", verifier)])
        guard let tokens, let refresh = tokens.refresh else { return problem = "เชื่อมต่อไม่สำเร็จ ตรวจ Client ID แล้วลองใหม่" }
        guard Keychain.save(refresh) else { return problem = "บันทึกลงพวงกุญแจไม่สำเร็จ" }
        keep(tokens)
        setConnected(true)
    }

    private func tokens(_ fields: [(String, String)]) async -> (SpotifyLibrary.Tokens?, isSignedOut: Bool) {
        var request = URLRequest(url: SpotifyLibrary.tokenURL, timeoutInterval: 15)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = SpotifyLibrary.form(fields)
        guard let (data, _) = try? await network.data(for: request) else { return (nil, false) }
        return (try? JSONDecoder().decode(SpotifyLibrary.Tokens.self, from: data), SpotifyLibrary.isSignedOut(data))
    }

    private func keep(_ tokens: SpotifyLibrary.Tokens) {
        access = (tokens.access, .now + tokens.lifetime - 60)
    }

    private func setConnected(_ on: Bool) {
        isConnected = on
        UserDefaults.standard.set(on, forKey: SettingsKey.spotifyConnected)
        onChange()
    }

    private func forget() {
        renewal?.cancel()
        (renewal, access) = (nil, nil)
        Keychain.delete()
        setConnected(false)
    }

    /// One renewal at a time, because Spotify may cancel the old refresh token.
    private func token() async -> String? {
        if let access, access.until > .now { return access.token }
        if let renewal { return await renewal.value }
        let task = Task { () -> String? in
            guard let refresh = Keychain.read() else { return nil }
            let (tokens, isSignedOut) = await tokens([("grant_type", "refresh_token"), ("refresh_token", refresh), ("client_id", clientID)])
            guard !Task.isCancelled else { return nil }
            if isSignedOut {
                forget()
                problem = "การเชื่อมต่อหมดอายุ เชื่อมต่อใหม่ได้เลย"
            }
            guard let tokens else { return nil }
            if let new = tokens.refresh { _ = Keychain.save(new) }
            keep(tokens)
            return tokens.access
        }
        renewal = task
        let token = await task.value
        if renewal == task { renewal = nil }
        return token
    }

    // MARK: Liking

    /// Nil when it isn't known.
    func isLiked(_ trackID: String) async -> Bool? {
        await send("GET", SpotifyLibrary.isLikedURL(trackID)).flatMap(SpotifyLibrary.isLiked)
    }

    /// Says whether it worked.
    func setLiked(_ on: Bool, _ trackID: String) async -> Bool {
        await send(on ? "PUT" : "DELETE", SpotifyLibrary.likeURL(trackID)) != nil
    }

    private func send(_ method: String, _ url: URL) async -> Data? {
        guard isConnected, let token = await token() else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        guard let (data, response) = try? await network.data(for: request) else { return nil }
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200:
            problem = nil
            return data
        case 401: access = nil // Asks for a new one next time.
        case 403: problem = "Spotify ไม่ให้ใช้ เจ้าของแอปใน Dashboard ต้องมี Premium และเพิ่มบัญชีนี้ใน User Management"
        case 429: problem = "Spotify จำกัดจำนวนครั้ง ลองใหม่ภายหลัง"
        default: break
        }
        return nil
    }

    private final class Anchor: NSObject, ASWebAuthenticationPresentationContextProviding {
        func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
            NSApp.keyWindow ?? NSApp.windows.first ?? ASPresentationAnchor()
        }
    }
}

/// One password item for the refresh token.
private enum Keychain {
    private static var item: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: (Bundle.main.bundleIdentifier ?? "MyIsland") + ".spotify", kSecAttrAccount: "refresh"]
    }

    static func save(_ text: String) -> Bool {
        let value = [kSecValueData: Data(text.utf8)]
        let status = SecItemUpdate(item as CFDictionary, value as CFDictionary)
        if status == errSecItemNotFound { return SecItemAdd(item.merging(value) { $1 } as CFDictionary, nil) == errSecSuccess }
        return status == errSecSuccess
    }

    static func read() -> String? {
        var result: CFTypeRef?
        let query = item.merging([kSecReturnData: true]) { $1 }
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    static func delete() { SecItemDelete(item as CFDictionary) }
}
