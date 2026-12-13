import Foundation
import Combine
import UIKit
import UserNotifications
import FirebaseAuth
import FirebaseMessaging

@MainActor
final class ParishPushManager: ObservableObject {
    @Published private(set) var statusMessage = ""
    @Published private(set) var isRegistered = false

    private let tokenStorageKey = "parish.fcm.registrationToken"

    func enable(language: ParishLanguage) async {
        isRegistered = false
        UserDefaults.standard.set(language.rawValue, forKey: "parish.language")
        guard let user = Auth.auth().currentUser else {
            statusMessage = "Please sign in before enabling notifications."
            return
        }
        do {
            try await user.reload()
            guard Auth.auth().currentUser?.isEmailVerified == true else {
                statusMessage = "Please verify your email before enabling notifications."
                return
            }
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
            guard granted else {
                statusMessage = "Notification permission was not granted."
                return
            }
            if let savedToken = UserDefaults.standard.string(forKey: tokenStorageKey),
               !savedToken.isEmpty {
                await register(fcmToken: savedToken)
            } else {
                UIApplication.shared.registerForRemoteNotifications()
                statusMessage = "Notification permission granted. Registering this iPhone…"
            }
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func setRegistrationFailure(_ error: Error) {
        isRegistered = false
        statusMessage = "Apple push registration failed: \(error.localizedDescription)"
    }

    func resetForSignedOut() {
        isRegistered = false
        statusMessage = ""
    }

    func register(fcmToken: String) async {
        let token = fcmToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return }
        // FCM can issue or refresh its token before the parishioner signs in.
        // Retain it locally, then associate it with the verified account later.
        UserDefaults.standard.set(token, forKey: tokenStorageKey)
        guard let user = Auth.auth().currentUser else {
            statusMessage = "Sign in to register this device for notifications."
            return
        }
        do {
            try await user.reload()
            guard Auth.auth().currentUser?.isEmailVerified == true else {
                statusMessage = "Verify your email before registering notifications."
                return
            }
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            guard settings.authorizationStatus == .authorized
                    || settings.authorizationStatus == .provisional
                    || settings.authorizationStatus == .ephemeral else {
                statusMessage = "Allow notifications on this iPhone before registering it."
                return
            }

            let idToken = try await user.getIDToken()
            let language = UserDefaults.standard.string(forKey: "parish.language") ?? "en"
            let url = URL(string: "https://notre-dame-du-secours-api.notredamedusecours5.workers.dev/register-device")!
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(idToken)", forHTTPHeaderField: "Authorization")
            let savedPreferences = UserDefaults.standard.dictionary(forKey: "parish.notificationPreferences") as? [String: Bool] ?? [:]
            let notificationPreferences: [String: Bool] = [
                "announcements": savedPreferences["announcements"] ?? true,
                "massSchedule": savedPreferences["massSchedule"] ?? true,
                "parishLife": savedPreferences["parishLife"] ?? false,
                "prayerReplies": savedPreferences["prayerReplies"] ?? true
            ]
            let body: [String: Any] = [
                "uid": user.uid,
                "token": token,
                "platform": "ios",
                "language": ["ar", "en", "fr", "it"].contains(language) ? language : "en",
                "preferences": notificationPreferences
            ]
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                let message = String(data: data, encoding: .utf8) ?? "Notification registration failed."
                throw ParishPushError.registrationFailed(message)
            }
            isRegistered = true
            statusMessage = "This iPhone is registered for parish notifications."
        } catch {
            isRegistered = false
            statusMessage = error.localizedDescription
        }
    }
}

enum ParishPushError: LocalizedError {
    case registrationFailed(String)

    var errorDescription: String? {
        switch self {
        case .registrationFailed(let message):
            return message
        }
    }
}

final class ParishAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, MessagingDelegate {
    static weak var pushManager: ParishPushManager?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        let firebaseReady = ParishFirebase.configure()
        UNUserNotificationCenter.current().delegate = self
        if firebaseReady {
            Messaging.messaging().delegate = self
        }
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        // Associate Apple's device token with Firebase Messaging. The FCM token,
        // not this raw APNs token, is what the parish notification service stores.
        guard ParishFirebase.isConfigured else { return }
        Messaging.messaging().apnsToken = deviceToken
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        Task { @MainActor in
            Self.pushManager?.setRegistrationFailure(error)
        }
    }

    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        guard let fcmToken, !fcmToken.isEmpty else { return }
        Task { @MainActor in
            await Self.pushManager?.register(fcmToken: fcmToken)
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let data = response.notification.request.content.userInfo
        let rawSection = data["section"] as? String ?? ""
        let section = rawSection == "prayerReplies"
            ? "prayerRequests"
            : (rawSection.isEmpty && (data["type"] as? String) == "prayer_reply" ? "prayerRequests" : rawSection)
        if !section.isEmpty {
            var route: [String: Any] = ["section": section]
            if let massDate = (data["massDate"] as? String) ?? (data["date"] as? String) {
                route["massDate"] = massDate
            }
            if let massID = data["massId"] as? String {
                route["massId"] = massID
            }
            UserDefaults.standard.set(route, forKey: "parish.pendingNotificationRoute")
            NotificationCenter.default.post(
                name: .parishOpenSection,
                object: nil,
                userInfo: route
            )
        }
        completionHandler()
    }
}

extension Notification.Name {
    static let parishOpenSection = Notification.Name("parishOpenSection")
}
