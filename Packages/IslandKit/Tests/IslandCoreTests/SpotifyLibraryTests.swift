import Foundation
import Testing
@testable import IslandCore

@Test func signsInWithAProofAndNoSecret() throws {
    // The example in RFC 7636.
    #expect(SpotifyLibrary.challenge(for: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk") == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
    let secret = SpotifyLibrary.makeSecret()
    #expect((43...128).contains(secret.count) && secret != SpotifyLibrary.makeSecret())
    let url = SpotifyLibrary.signInURL(clientID: "abc", verifier: secret, state: "s1").absoluteString
    #expect(url.contains("code_challenge_method=S256") && !url.contains(secret))
}

@Test func acceptsOnlyItsOwnCallback() throws {
    func code(_ text: String) -> String? { SpotifyLibrary.code(from: URL(string: text)!, state: "s1") }
    #expect(code("myisland-spotify://callback?code=c&state=s1") == "c")
    #expect(code("myisland-spotify://callback?code=c&state=other") == nil)
    #expect(code("myisland-spotify://callback?error=access_denied&state=s1") == nil)
    #expect(code("https://example.com/?code=c&state=s1") == nil)
}

@Test func readsSpotifyReplies() throws {
    let first = try JSONDecoder().decode(SpotifyLibrary.Tokens.self, from: Data(#"{"access_token":"a","token_type":"Bearer","expires_in":3600,"refresh_token":"r"}"#.utf8))
    #expect(first.access == "a" && first.refresh == "r" && first.lifetime == 3600)
    let next = try JSONDecoder().decode(SpotifyLibrary.Tokens.self, from: Data(#"{"access_token":"b","expires_in":3600}"#.utf8))
    #expect(next.refresh == nil)
    #expect(SpotifyLibrary.isLiked(from: Data("[true]".utf8)) == true)
    #expect(SpotifyLibrary.isLiked(from: Data("{}".utf8)) == nil)
    #expect(SpotifyLibrary.isSignedOut(Data(#"{"error":"invalid_grant"}"#.utf8)))
    #expect(!SpotifyLibrary.isSignedOut(Data(#"{"error":"invalid_client"}"#.utf8)))
}

@Test func writesAddressesAndForms() {
    #expect(SpotifyLibrary.isLikedURL("spotify:track:1").absoluteString.hasPrefix("https://api.spotify.com/v1/me/library/contains?uris=spotify"))
    #expect(SpotifyLibrary.canLike("spotify:track:1") && !SpotifyLibrary.canLike("spotify:episode:1") && !SpotifyLibrary.canLike("spotify:local:1"))
    #expect(String(decoding: SpotifyLibrary.form([("a", "x&y"), ("b", "m://c")]), as: UTF8.self) == "a=x%26y&b=m%3A%2F%2Fc")
    #expect(SpotifyLibrary.isClientID(String(repeating: "a1", count: 16)) && !SpotifyLibrary.isClientID("a1") && !SpotifyLibrary.isClientID(String(repeating: "z", count: 32)))
}
