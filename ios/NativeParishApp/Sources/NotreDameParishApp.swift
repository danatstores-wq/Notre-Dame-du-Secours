import SwiftUI

@main
struct NotreDameParishApp: App {
    @StateObject private var appState = ParishAppState()

    var body: some Scene {
        WindowGroup {
            ParishHomeView()
                .environmentObject(appState)
                .preferredColorScheme(.dark)
        }
    }
}
