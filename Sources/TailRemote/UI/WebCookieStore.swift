import Foundation
import WebKit

/// Removes only the cookies belonging to one host. Used after changing that
/// host's access token so the viewer cannot silently authenticate with a stale
/// HttpOnly cookie while the stored token is wrong.
enum WebCookieStore {
    @MainActor
    static func clearCookies(for host: Host) async {
        let store = WKWebsiteDataStore.default().httpCookieStore
        let cookies: [HTTPCookie] = await withCheckedContinuation { continuation in
            store.getAllCookies { cookies in
                continuation.resume(returning: cookies)
            }
        }

        for cookie in cookies where matches(cookie.domain, host.address) {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                store.delete(cookie) {
                    continuation.resume()
                }
            }
        }
    }

    private static func matches(_ cookieDomain: String, _ hostAddress: String) -> Bool {
        let domain = cookieDomain
            .lowercased()
            .trimmingCharacters(in: CharacterSet(charactersIn: "."))
        let address = hostAddress.lowercased()
        if address == domain { return true }
        if address.hasSuffix("." + domain) { return true }
        if domain.hasSuffix("." + address) { return true }
        return false
    }
}
