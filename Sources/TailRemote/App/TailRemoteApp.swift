import SwiftUI

@main
@MainActor
struct TailRemoteApp: App {
    @StateObject private var store = HostStore()
    @StateObject private var updates = UpdateManager()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(store)
                .environmentObject(updates)
                .preferredColorScheme(.dark)
        }
    }
}
