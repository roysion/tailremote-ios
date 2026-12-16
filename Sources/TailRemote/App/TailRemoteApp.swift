import SwiftUI

@main
@MainActor
struct TailRemoteApp: App {
    @StateObject private var store = HostStore()

    var body: some Scene {
        WindowGroup {
            HostListView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}
