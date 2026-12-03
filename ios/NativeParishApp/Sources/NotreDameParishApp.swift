import SwiftUI

@main
struct NotreDameParishApp: App {
    @StateObject private var appState = ParishAppState()
    @StateObject private var backend = ParishBackend()
    @StateObject private var pushManager = ParishPushManager()
    @UIApplicationDelegateAdaptor(ParishAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ParishHomeView()
                .environmentObject(appState)
                .environmentObject(backend)
                .environmentObject(pushManager)
                .preferredColorScheme(.dark)
                .onAppear { ParishAppDelegate.pushManager = pushManager }
        }
    }
}
