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
                    registerCachedPushTokenIfEligible()
                }
                .onChange(of: backend.userID) { userID in
                    if userID == nil {
                        pushManager.resetForSignedOut()
                    } else {
                        registerCachedPushTokenIfEligible()
                    }
                }
                .onChange(of: backend.isEmailVerified) { isVerified in
                    if isVerified {
                        // Verification can become true after the UID change callback;
                        // observe it too so the cached token is not missed.
                        registerCachedPushTokenIfEligible()
                    }
                }
        }
    }

    private func registerCachedPushTokenIfEligible() {
        guard backend.userID != nil, backend.isEmailVerified,
              let savedToken = UserDefaults.standard.string(forKey: "parish.apns.deviceToken"),
              let tokenData = Data(base64Encoded: savedToken) else { return }
        Task { await pushManager.register(deviceToken: tokenData) }
    }
}
