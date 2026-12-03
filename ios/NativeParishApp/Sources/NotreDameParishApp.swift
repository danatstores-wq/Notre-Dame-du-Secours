import SwiftUI

@main
struct NotreDameParishApp: App {
    @StateObject private var appState = ParishAppState()
    @StateObject private var backend = ParishBackend()

    var body: some Scene {
        WindowGroup {
            ParishHomeView()
                .environmentObject(appState)
                .environmentObject(backend)
                .preferredColorScheme(.dark)
        }
    }
}
