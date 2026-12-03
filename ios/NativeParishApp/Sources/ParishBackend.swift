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
        isEmailVerified = Auth.auth().currentUser?.isEmailVerified ?? false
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

        guard let payload = snapshot.data()?["payload"] as? [String: Any] else {
            if key == "prayers" {
                return try bundledPrayerLibrary()
            }
            return nil
        }

        let resolved: Any = key == "prayers"
            ? try mergedPrayerLibrary(saved: payload)
            : payload
        let data = try JSONSerialization.data(withJSONObject: resolved, options: [.prettyPrinted, .sortedKeys])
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

        let formatter = ISO8601DateFormatter()
        let records: [[String: Any]] = snapshot.documents.map { document in
            var fields = document.data()
            for (key, value) in fields {
                if let timestamp = value as? Timestamp {
                    fields[key] = formatter.string(from: timestamp.dateValue())
                }
            }
            fields["id"] = document.documentID
            return fields
        }
        let data = try JSONSerialization.data(withJSONObject: records, options: [.prettyPrinted, .sortedKeys])
        return String(data: data, encoding: .utf8) ?? "[]"
    }

    private func bundledPrayerLibrary() throws -> [String: Any] {
        guard let url = Bundle.main.url(forResource: "prayers", withExtension: "json") else {
            throw ParishBackendError.prayerLibraryUnavailable
        }
        let data = try Data(contentsOf: url)
        guard let value = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ParishBackendError.invalidPrayerLibrary
        }
        return value
    }

    // Mirrors the web app's merge rule: retain every bundled prayer, overlay
    // saved edits by ID, append priest-created prayers and categories.
    private func mergedPrayerLibrary(saved: [String: Any]) throws -> [String: Any] {
        let defaults = try bundledPrayerLibrary()
        let defaultCategories = defaults["categories"] as? [[String: Any]] ?? []
        let savedCategories = saved["categories"] as? [[String: Any]] ?? []

        var mergedCategories: [[String: Any]] = defaultCategories.map { defaultCategory in
            let categoryID = defaultCategory["id"] as? String
            let savedCategory = savedCategories.first {
                ($0["id"] as? String) == categoryID
            }
            let defaultPrayers = defaultCategory["prayers"] as? [[String: Any]] ?? []
            let savedPrayers = savedCategory?["prayers"] as? [[String: Any]] ?? []

            var mergedPrayers = defaultPrayers.map { defaultPrayer -> [String: Any] in
                guard let prayerID = defaultPrayer["id"] as? String,
                      let savedPrayer = savedPrayers.first(where: { ($0["id"] as? String) == prayerID })
                else { return defaultPrayer }
                return defaultPrayer.merging(savedPrayer) { _, new in new }
            }
            for savedPrayer in savedPrayers {
                let prayerID = savedPrayer["id"] as? String
                if !mergedPrayers.contains(where: { ($0["id"] as? String) == prayerID }) {
                    mergedPrayers.append(savedPrayer)
                }
            }

            var category = defaultCategory
            if let savedCategory {
                category.merge(savedCategory) { _, new in new }
            }
            category["prayers"] = mergedPrayers
            return category
        }

        for savedCategory in savedCategories {
            let categoryID = savedCategory["id"] as? String
            if !mergedCategories.contains(where: { ($0["id"] as? String) == categoryID }) {
                mergedCategories.append(savedCategory)
            }
        }

        var result = defaults
        result.merge(saved) { _, new in new }
        result["categories"] = mergedCategories
        return result
    }
}

enum ParishBackendError: LocalizedError {
    case firebaseNotConfigured
    case signInRequired
    case emailVerificationRequired
    case prayerLibraryUnavailable
    case invalidPrayerLibrary

    var errorDescription: String? {
        switch self {
        case .firebaseNotConfigured:
            return "Firebase setup is pending. Add the parish iOS GoogleService-Info.plist locally to enable live content."
        case .signInRequired:
            return "Please sign in to view your prayer requests."
        case .emailVerificationRequired:
            return "Please verify your email address before viewing prayer requests."
        case .prayerLibraryUnavailable:
            return "The bundled prayer library could not be found in this build."
        case .invalidPrayerLibrary:
            return "The bundled prayer library data is invalid."
        }
    }
}
