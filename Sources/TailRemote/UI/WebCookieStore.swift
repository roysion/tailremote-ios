import WebKit

/// Clears the persistent WKWebView cookies. Used after changing a host's
/// access token so the viewer cannot silently authenticate with a stale
/// HttpOnly cookie while the stored token is wrong.
enum WebCookieStore {
    @MainActor
    static func clearAll() {
        let store = WKWebsiteDataStore.default().httpCookieStore
        store.getAllCookies { cookies in
            for cookie in cookies {
                store.delete(cookie)
            }
        }
    }
}
