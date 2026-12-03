import Foundation
import Combine
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

@MainActor
final class ParishBackend: ObservableObject {
    @Published private(set) var isConfigured = false
    @Published private(set) var email: String?
    @Published private(set) var isEmailVerified = false

    private var authListener: AuthStateDidChangeListenerHandle?

    init() {
        // The Firebase plist is supplied locally after registering the iOS app
        // in the existing parish Firebase project. Never commit that file.
        guard Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist") != nil else {
            return
        }

        FirebaseApp.configure()
        isConfigured = true
        authListener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in
                self?.email = user?.email
                self?.isEmailVerified = user?.isEmailVerified ?? false
            }
        }
    }

    deinit {
        if let authListener {
            Auth.auth().removeStateDidChangeListener(authListener)
        }
    }

    func signIn(email: String, password: String) async throws {
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }
        _ = try await Auth.auth().signIn(withEmail: email, password: password)
        try await Auth.auth().currentUser?.reload()
        self.email = Auth.auth().currentUser?.email
        self.isEmailVerified = Auth.auth().currentUser?.isEmailVerified ?? false
    }

    func signOut() throws {
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }
        try Auth.auth().signOut()
        email = nil
        isEmailVerified = false
    }

    func loadSiteContent(key: String) async throws -> String? {
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }
        let snapshot = try await Firestore.firestore()
            .collection("siteContent")
            .document(key)
            .getDocument()

        guard let payload = snapshot.data()?["payload"] else { return nil }
        let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
        return String(data: data, encoding: .utf8)
    }

    func loadMyPrayerRequests() async throws -> String {
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }
        guard let user = Auth.auth().currentUser else { throw ParishBackendError.signInRequired }
        guard user.isEmailVerified else { throw ParishBackendError.emailVerificationRequired }

        let snapshot = try await Firestore.firestore()
            .collection("prayerRequests")
            .whereField("userId", isEqualTo: user.uid)
            .getDocuments()

        let records = snapshot.documents.map { ["id": $0.documentID, "data": $0.data()] as [String: Any] }
        let data = try JSONSerialization.data(withJSONObject: records, options: [.prettyPrinted, .sortedKeys])
        return String(data: data, encoding: .utf8) ?? "[]"
    }
}

enum ParishBackendError: LocalizedError {
    case firebaseNotConfigured
    case signInRequired
    case emailVerificationRequired

    var errorDescription: String? {
        switch self {
        case .firebaseNotConfigured:
            return "Firebase setup is pending. Add the parish iOS GoogleService-Info.plist locally to enable live content."
        case .signInRequired:
            return "Please sign in to view your prayer requests."
        case .emailVerificationRequired:
            return "Please verify your email address before viewing prayer requests."
        }
    }
}
