import SwiftUI

@main
struct NotreDameParishApp: App {
    @StateObject private var appState = ParishAppState()
    @StateObject private var backend = ParishBackend()
    @StateObject private var pushManager = ParishPushManager()
    @StateObject private var favorites = ParishFavoritesStore()
    @UIApplicationDelegateAdaptor(ParishAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ParishHomeView()
                .environmentObject(appState)
                .environmentObject(backend)
                .environmentObject(pushManager)
                .environmentObject(favorites)
                .preferredColorScheme(.dark)
                .onAppear {
                    ParishAppDelegate.pushManager = pushManager
                    if backend.userID != nil, backend.isEmailVerified,
                       let savedToken = UserDefaults.standard.string(forKey: "parish.apns.deviceToken"),
                       let tokenData = Data(base64Encoded: savedToken) {
                        Task { await pushManager.register(deviceToken: tokenData) }
                    }
                }
                .onChange(of: backend.userID) { userID in
                    guard userID != nil, backend.isEmailVerified,
                          let savedToken = UserDefaults.standard.string(forKey: "parish.apns.deviceToken"),
                          let tokenData = Data(base64Encoded: savedToken) else { return }
                    // Re-associate the cached APNs token with each newly signed-in account.
                    Task { await pushManager.register(deviceToken: tokenData) }
                }
        }
    }
}
