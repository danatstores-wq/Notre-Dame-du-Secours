import Foundation
import Combine
import CryptoKit
import FirebaseAuth
import FirebaseFirestore

@MainActor
final class ParishBackend: ObservableObject {
    @Published private(set) var isConfigured = false
    @Published private(set) var email: String?
    @Published private(set) var userID: String?
    @Published private(set) var displayName: String?
    @Published private(set) var isEmailVerified = false
    @Published private(set) var notificationInbox: [ParishNotificationRecord] = []

    private var authListener: AuthStateDidChangeListenerHandle?
    private var notificationListener: ListenerRegistration?
    private var notificationListenerUID: String?

    init() {
        guard ParishFirebase.configure() else { return }
        isConfigured = true
        // Firebase iOS Auth persists credentials in the Keychain. Match the Android
        // session-only option by clearing a non-remembered session on the next launch.
        let shouldClearSession = UserDefaults.standard.object(forKey: "parish.auth.rememberMe") as? Bool == false
        let previousUser = shouldClearSession ? Auth.auth().currentUser : nil
        authListener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in
                self?.userID = user?.uid
                self?.email = user?.email
                self?.displayName = user?.displayName
                self?.isEmailVerified = user?.isEmailVerified ?? false
                if let user, user.isEmailVerified {
                    self?.startNotificationInboxListener(uid: user.uid)
                } else {
                    self?.stopNotificationInboxListener()
                }
            }
        }
        if let previousUser {
            Task { @MainActor [weak self] in
                guard let self else { return }
                // Best-effort cleanup before ending a session-only login.
                try? await self.unregisterCurrentDevice(for: previousUser)
                try? Auth.auth().signOut()
            }
        }
    }

    deinit {
        if let authListener {
            Auth.auth().removeStateDidChangeListener(authListener)
        }
        notificationListener?.remove()
    }

    private func startNotificationInboxListener(uid: String) {
        guard isConfigured, !uid.isEmpty else { return }
        if notificationListenerUID == uid, notificationListener != nil { return }
        notificationListener?.remove()
        notificationListenerUID = uid
        notificationInbox = []
        let query = Firestore.firestore()
            .collection("users").document(uid)
            .collection("notificationInbox")
            .order(by: "createdAt", descending: true)
            .limit(to: 50)
        notificationListener = query.addSnapshotListener { [weak self] snapshot, error in
            guard let snapshot, error == nil else { return }
            Task { @MainActor in
                // A snapshot already queued by the previous account can arrive
                // after its listener is removed. Never publish it into the new
                // account's inbox.
                guard let self, self.notificationListenerUID == uid else { return }
                self.notificationInbox = snapshot.documents.map { document in
                    let data = document.data()
                    return ParishNotificationRecord(
                        id: document.documentID,
                        category: data["category"] as? String ?? "",
                        section: data["section"] as? String ?? "",
                        title: data["title"] as? String ?? "",
                        body: data["body"] as? String ?? "",
                        createdAt: (data["createdAt"] as? Timestamp)?.dateValue(),
                        isRead: data["read"] as? Bool ?? false,
                        data: data["data"] as? [String: String] ?? [:]
                    )
                }
            }
        }
    }

    private func stopNotificationInboxListener() {
        notificationListener?.remove()
        notificationListener = nil
        notificationListenerUID = nil
        notificationInbox = []
    }

    func signIn(email: String, password: String, rememberMe: Bool = true) async throws {
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }
        _ = try await Auth.auth().signIn(withEmail: email, password: password)
        UserDefaults.standard.set(rememberMe, forKey: "parish.auth.rememberMe")
        try await Auth.auth().currentUser?.reload()
        userID = Auth.auth().currentUser?.uid
        self.email = Auth.auth().currentUser?.email
        displayName = Auth.auth().currentUser?.displayName
        isEmailVerified = Auth.auth().currentUser?.isEmailVerified ?? false
        if isEmailVerified, let user = Auth.auth().currentUser {
            startNotificationInboxListener(uid: user.uid)
        } else {
            stopNotificationInboxListener()
        }
    }

    /// Sends a fresh verification email without leaving the unverified account signed in.
    /// Returns true when the address is already verified.
    func resendVerification(email: String, password: String) async throws -> Bool {
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanEmail.isEmpty, !password.isEmpty else {
            throw ParishBackendError.invalidRegistration
        }
        let credential = try await Auth.auth().signIn(withEmail: cleanEmail, password: password)
        let user = credential.user
        do {
            try await user.reload()
            guard Auth.auth().currentUser?.uid == user.uid else {
                throw ParishBackendError.signInRequired
            }
            let alreadyVerified = user.isEmailVerified
            if !alreadyVerified {
                try await user.sendEmailVerification()
            }
            try await signOut()
            return alreadyVerified
        } catch {
            try? await signOut()
            throw error
        }
    }

    func createAccount(name: String, email: String, password: String, language: String, acceptedPolicies: Bool) async throws {
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }
        guard acceptedPolicies else { throw ParishBackendError.policyAcceptanceRequired }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty, cleanName.count <= 80, !cleanEmail.isEmpty, password.count >= 6 else { throw ParishBackendError.invalidRegistration }
        let credential = try await Auth.auth().createUser(withEmail: cleanEmail, password: password)
        let user = credential.user
        do {
            let profile = user.createProfileChangeRequest()
            profile.displayName = cleanName
            try await profile.commitChanges()
            try await Firestore.firestore().collection("users").document(user.uid).setData([
                "notificationPreferences": ["announcements": true, "massSchedule": true, "parishLife": false, "prayerReplies": true],
                "language": language,
                "policiesAcceptedAt": FieldValue.serverTimestamp(),
                "policyAcceptanceMethod": "in_app_registration"
            ])
            try await user.sendEmailVerification()
            try await signOut()
        } catch {
            // Do not leave a newly created, possibly unverified account active
            // in the app when profile setup or verification delivery fails.
            try? await signOut()
            throw error
        }
    }

    func updateMyProfileName(_ name: String) async throws {
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }
        guard let user = Auth.auth().currentUser else { throw ParishBackendError.signInRequired }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty, cleanName.count <= 80 else { throw ParishBackendError.invalidProfileName }
        let profile = user.createProfileChangeRequest()
        profile.displayName = cleanName
        try await profile.commitChanges()
        displayName = cleanName
    }

    /// Permanently deletes the signed-in parishioner's account and private records.
    /// Shared parish content (Mass schedules, announcements, prayer library and media) is untouched.
    func deleteMyAccount(password: String) async throws {
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }
        guard let user = Auth.auth().currentUser,
              let email = user.email,
              !password.isEmpty else { throw ParishBackendError.signInRequired }

        // Firebase requires recent authentication before deleting an account.
        let credential = EmailAuthProvider.credential(withEmail: email, password: password)
        _ = try await user.reauthenticate(with: credential)
        let uid = user.uid
        let db = Firestore.firestore()

        do {
            // Delete only records owned by this UID. Read and delete at most 450
            // documents per pass so large accounts do not require an unbounded read.
            try await deleteMatchingDocuments(
                in: db.collection("prayerRequests").whereField("userId", isEqualTo: uid),
                database: db
            )

            let userRef = db.collection("users").document(uid)
            try await deleteMatchingDocuments(in: userRef.collection("notificationInbox"), database: db)
            try await deleteMatchingDocuments(in: userRef.collection("devices"), database: db)

            // Delete the profile after its subcollections; Firestore does not cascade-delete.
            try await userRef.delete()
            stopNotificationInboxListener()
            try await user.delete()
            userID = nil
            self.email = nil
            displayName = nil
            isEmailVerified = false
            UserDefaults.standard.removeObject(forKey: "parish.auth.rememberMe")
        } catch {
            // Cleanup is intentionally idempotent: the signed-in user can retry
            // after any partial Firestore deletion while the Auth account remains.
            throw ParishBackendError.accountDeletionIncomplete(error.localizedDescription)
        }
    }

    private func deleteMatchingDocuments(in query: Query, database: Firestore) async throws {
        while true {
            let snapshot = try await query.limit(to: 450).getDocuments()
            guard !snapshot.documents.isEmpty else { return }
            let batch = database.batch()
            for document in snapshot.documents {
                batch.deleteDocument(document.reference)
            }
            try await batch.commit()
        }
    }

    /// Removes this account's device-token record before ending the session.
    /// Firestore rules explicitly allow an account owner to delete their own device record.
    private func unregisterCurrentDevice(for user: User) async throws {
        guard let savedToken = UserDefaults.standard.string(forKey: "parish.apns.deviceToken"),
              let tokenData = Data(base64Encoded: savedToken) else { return }
        let token = tokenData.map { String(format: "%02.2hhx", $0) }.joined()
        let digest = SHA256.hash(data: Data("ios:\(token)".utf8))
        let deviceID = "ios_" + digest.map { String(format: "%02x", $0) }.joined()
        try await Firestore.firestore()
            .collection("users").document(user.uid)
            .collection("devices").document(deviceID)
            .delete()
    }

    func signOut() async throws {
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }
        if let user = Auth.auth().currentUser {
            // If remote removal fails, keep the session active so the user can retry;
            // signing out first could leave this phone receiving the previous user's alerts.
            try await unregisterCurrentDevice(for: user)
        }
        try Auth.auth().signOut()
        userID = nil
        email = nil
        displayName = nil
        isEmailVerified = false
        stopNotificationInboxListener()
    }

    func loadNotificationInbox(limit: Int = 50) async throws -> [ParishNotificationRecord] {
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }
        guard let user = Auth.auth().currentUser else { throw ParishBackendError.signInRequired }
        try await user.reload()
        guard Auth.auth().currentUser?.isEmailVerified == true else {
            throw ParishBackendError.emailVerificationRequired
        }
        startNotificationInboxListener(uid: user.uid)
        return Array(notificationInbox.prefix(max(1, min(limit, 100))))
    }

    func markSectionNotificationsRead(for section: ParishSection) async throws {
        let acceptedSections: [String]
        switch section {
        case .massSchedule: acceptedSections = ["massSchedule"]
        case .announcements: acceptedSections = ["announcements"]
        case .parishLife: acceptedSections = ["parishLife"]
        case .prayerRequests: acceptedSections = ["prayerRequests", "prayerReplies", "prayer_reply"]
        default: return
        }
        let ids = notificationInbox
            .filter { !$0.isRead && acceptedSections.contains($0.section) }
            .map(\.id)
        guard !ids.isEmpty else { return }
        try await markNotificationsRead(ids: ids)
        let readIDs = Set(ids)
        notificationInbox = notificationInbox.map { item in
            guard readIDs.contains(item.id) else { return item }
            return ParishNotificationRecord(
                id: item.id,
                category: item.category,
                section: item.section,
                title: item.title,
                body: item.body,
                createdAt: item.createdAt,
                isRead: true,
                data: item.data
            )
        }
    }

    func markNotificationsRead(ids: [String]) async throws {
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }
        guard let user = Auth.auth().currentUser else { throw ParishBackendError.signInRequired }
        let safeIDs = Array(Set(ids.filter { !$0.isEmpty })).prefix(450)
        guard !safeIDs.isEmpty else { return }
        let collection = Firestore.firestore().collection("users").document(user.uid).collection("notificationInbox")
        let batch = Firestore.firestore().batch()
        for id in safeIDs {
            batch.updateData([
                "read": true,
                "readAt": FieldValue.serverTimestamp()
            ], forDocument: collection.document(id))
        }
        try await batch.commit()

        // Keep the server-side badge counter in sync with the inbox read state.
        do {
            let idToken = try await user.getIDToken()
            let url = URL(string: "https://notre-dame-du-secours-api.notredamedusecours5.workers.dev/notification-badge")!
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(idToken)", forHTTPHeaderField: "Authorization")
            request.httpBody = try JSONSerialization.data(withJSONObject: ["action": "read", "ids": Array(safeIDs)])
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw ParishNotificationError.badgeSyncFailed
            }
        } catch {
            // The Firestore read state remains authoritative; badge can be refreshed later.
        }
    }

    func loadNotificationPreferences() async throws -> [String: Bool] {
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }
        guard let user = Auth.auth().currentUser else { throw ParishBackendError.signInRequired }
        let snapshot = try await Firestore.firestore().collection("users").document(user.uid).getDocument()
        let saved = snapshot.data()?["notificationPreferences"] as? [String: Bool] ?? [:]
        return [
            "announcements": saved["announcements"] ?? true,
            "massSchedule": saved["massSchedule"] ?? true,
            "parishLife": saved["parishLife"] ?? false,
            "prayerReplies": saved["prayerReplies"] ?? true
        ]
    }

    func saveNotificationPreferences(_ preferences: [String: Bool], language: ParishLanguage) async throws {
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }
        guard let user = Auth.auth().currentUser else { throw ParishBackendError.signInRequired }
        try await user.reload()
        guard user.isEmailVerified else { throw ParishBackendError.emailVerificationRequired }

        let normalized: [String: Bool] = [
            "announcements": preferences["announcements"] != false,
            "massSchedule": preferences["massSchedule"] != false,
            "parishLife": preferences["parishLife"] == true,
            "prayerReplies": preferences["prayerReplies"] != false
        ]
        let db = Firestore.firestore()
        try await db.collection("users").document(user.uid).setData([
            "notificationPreferences": normalized,
            "language": language.rawValue
        ], merge: true)

        let devices = try await db.collection("users").document(user.uid).collection("devices").getDocuments()
        let batch = db.batch()
        for device in devices.documents.prefix(450) {
            batch.updateData(["preferences": normalized], forDocument: device.reference)
        }
        if !devices.documents.isEmpty { try await batch.commit() }
    }

    func loadSiteContent(key: String) async throws -> String? {
        if key == "prayers", !isConfigured {
            return try cachedPrayerLibraryString() ?? bundledPrayerLibraryString()
        }
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }

        do {
            let snapshot = try await Firestore.firestore()
                .collection("siteContent")
                .document(key)
                .getDocument()

            guard let payload = snapshot.data()?["payload"] as? [String: Any] else {
                if key == "prayers" {
                    let bundled = try bundledPrayerLibraryString()
                    cachePrayerLibrary(bundled)
                    return bundled
                }
                return nil
            }

            let resolved: Any = key == "prayers"
                ? try mergedPrayerLibrary(saved: payload)
                : payload
            let data = try JSONSerialization.data(withJSONObject: resolved, options: [.prettyPrinted, .sortedKeys])
            let json = String(data: data, encoding: .utf8)
            if key == "prayers", let json { cachePrayerLibrary(json) }
            return json
        } catch {
            if key == "prayers" {
                if let cached = cachedPrayerLibraryString() { return cached }
                return try bundledPrayerLibraryString()
            }
            throw error
        }
    }

    private func cachedPrayerLibraryString() -> String? {
        UserDefaults.standard.string(forKey: "parish.prayerLibrary.cachedJSON")
    }

    private func cachePrayerLibrary(_ json: String) {
        UserDefaults.standard.set(json, forKey: "parish.prayerLibrary.cachedJSON")
    }

    /// Publishes a visual-editor payload to the existing siteContent/{key}.payload contract.
    /// This client-side gate complements (and does not replace) the Firestore security rules.
    @discardableResult
    func saveSiteContent(key: String, json: String) async throws -> ParishContentNotificationResult {
        try await requireVerifiedPriest()
        guard let user = Auth.auth().currentUser else { throw ParishBackendError.signInRequired }
        let allowedKeys: Set<String> = ["massSchedule", "announcements", "prayers", "parishLife", "faithContent"]
        guard allowedKeys.contains(key),
              let data = json.data(using: .utf8),
              let payload = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              JSONSerialization.isValidJSONObject(payload) else {
            throw ParishBackendError.invalidSiteContent
        }
        let contentRef = Firestore.firestore().collection("siteContent").document(key)
        let oldSnapshot = try await contentRef.getDocument()
        let oldPayload = oldSnapshot.data()?["payload"] as? [String: Any] ?? [:]
        let hasNewContent = Self.hasNewNotificationContent(previous: oldPayload, next: payload)
        try await contentRef.setData([
            "payload": payload,
            "updatedAt": FieldValue.serverTimestamp(),
            "updatedBy": user.uid
        ], merge: true)

        // Notify only when content/media is newly added; edits and deletions stay silent.
        guard ["announcements", "parishLife", "massSchedule"].contains(key), hasNewContent else {
            return .notRequired
        }
        do {
            let idToken = try await user.getIDToken()
            let url = URL(string: "https://notre-dame-du-secours-api.notredamedusecours5.workers.dev/notify-content")!
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(idToken)", forHTTPHeaderField: "Authorization")
            request.httpBody = try JSONSerialization.data(withJSONObject: ["key": key])
            let (responseData, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode),
                  let result = try JSONSerialization.jsonObject(with: responseData) as? [String: Any] else {
                return .unavailable
            }
            return ParishContentNotificationResult(
                sent: result["sent"] as? Int ?? 0,
                failed: result["failed"] as? Int ?? 0,
                pendingApple: result["pendingApple"] as? Int ?? 0
            )
        } catch {
            // Content is already saved. Do not retry automatically: that could duplicate pushes.
            return .unavailable
        }
    }


    private static func hasNewNotificationContent(previous: [String: Any], next: [String: Any]) -> Bool {
        func collect(_ value: Any, into tokens: inout Set<String>) {
            if let array = value as? [Any] { array.forEach { collect($0, into: &tokens) }; return }
            if let object = value as? [String: Any] {
                for (key, child) in object {
                    if ["id", "fileId", "fileID", "url", "downloadURL", "path", "storagePath"].contains(key),
                       let string = child as? String, !string.isEmpty { tokens.insert(key + ":" + string) }
                    collect(child, into: &tokens)
                }
            }
        }
        var oldTokens = Set<String>(), newTokens = Set<String>()
        collect(previous, into: &oldTokens)
        collect(next, into: &newTokens)
        return !newTokens.subtracting(oldTokens).isEmpty
    }

    func loadMyPrayerRequests() async throws -> String {
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }
        guard let user = Auth.auth().currentUser else { throw ParishBackendError.signInRequired }
        try await user.reload()
        guard Auth.auth().currentUser?.isEmailVerified == true else {
            throw ParishBackendError.emailVerificationRequired
        }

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

    func submitPrayerRequest(message: String) async throws {
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }
        guard let user = Auth.auth().currentUser else { throw ParishBackendError.signInRequired }
        try await user.reload()
        guard Auth.auth().currentUser?.isEmailVerified == true else {
            throw ParishBackendError.emailVerificationRequired
        }

        let cleanedMessage = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedMessage.isEmpty, cleanedMessage.count <= 5000 else {
            throw ParishBackendError.invalidPrayerRequest
        }

        let userSnapshot = try await Firestore.firestore()
            .collection("users")
            .document(user.uid)
            .getDocument()
        guard userSnapshot.data()?["prayerBlocked"] as? Bool != true else {
            throw ParishBackendError.prayerRequestsBlocked
        }

        let requestDocument = Firestore.firestore()
            .collection("prayerRequests")
            .document()
        try await requestDocument.setData([
            "userId": user.uid,
            "email": user.email ?? "",
            "name": user.displayName ?? "",
            "message": cleanedMessage,
            "createdAt": FieldValue.serverTimestamp(),
            "status": "new"
        ])
    }


    var isPriest: Bool {
        ParishAccess.isVerifiedPriest(email: email, emailVerified: isEmailVerified)
    }

    func loadAllPrayerRequests() async throws -> [ParishPrayerAdminRecord] {
        try await requireVerifiedPriest()
        let snapshot = try await Firestore.firestore()
            .collection("prayerRequests")
            .order(by: "createdAt", descending: true)
            .getDocuments()
        return snapshot.documents.map { document in
            let data = document.data()
            return ParishPrayerAdminRecord(
                id: document.documentID,
                userId: data["userId"] as? String ?? "",
                email: data["email"] as? String ?? "",
                name: data["name"] as? String ?? "",
                message: data["message"] as? String ?? "",
                reply: data["reply"] as? String ?? "",
                status: data["status"] as? String ?? "new",
                createdAt: (data["createdAt"] as? Timestamp)?.dateValue()
            )
        }
    }

    func replyToPrayerRequest(id: String, reply: String) async throws {
        try await requireVerifiedPriest()
        let cleaned = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty, !cleaned.isEmpty, cleaned.count <= 3000 else {
            throw ParishBackendError.invalidPrayerReply
        }
        try await Firestore.firestore().collection("prayerRequests").document(id).updateData([
            "reply": cleaned,
            "repliedAt": FieldValue.serverTimestamp(),
            "repliedBy": Auth.auth().currentUser?.uid ?? "",
            "status": "replied"
        ])
    }

    func notifyPrayerReply(id: String) async -> Bool {
        guard let user = Auth.auth().currentUser,
              ParishAccess.isPriestEmail(user.email) else { return false }
        do {
            try await user.reload()
            guard Auth.auth().currentUser?.isEmailVerified == true else { return false }
            let idToken = try await user.getIDToken()
            let url = URL(string: "https://notre-dame-du-secours-api.notredamedusecours5.workers.dev/notify-prayer-reply")!
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(idToken)", forHTTPHeaderField: "Authorization")
            request.httpBody = try JSONSerialization.data(withJSONObject: ["requestId": id])
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { return false }
            return (200..<300).contains(http.statusCode)
        } catch {
            return false
        }
    }

    func setPrayerRequestBlocked(userId: String, blocked: Bool) async throws {
        try await requireVerifiedPriest()
        guard !userId.isEmpty else { throw ParishBackendError.invalidPrayerRequest }
        try await Firestore.firestore().collection("users").document(userId).setData([
            "prayerBlocked": blocked,
            "prayerBlockedAt": blocked ? FieldValue.serverTimestamp() : NSNull(),
            "prayerBlockedBy": Auth.auth().currentUser?.uid ?? ""
        ], merge: true)
    }

    func deletePrayerRequest(id: String) async throws {
        try await requireVerifiedPriest()
        guard !id.isEmpty else { throw ParishBackendError.invalidPrayerRequest }
        try await Firestore.firestore().collection("prayerRequests").document(id).delete()
    }

    private func requireVerifiedPriest() async throws {
        guard isConfigured else { throw ParishBackendError.firebaseNotConfigured }
        guard let user = Auth.auth().currentUser else { throw ParishBackendError.signInRequired }
        try await user.reload()
        guard ParishAccess.isVerifiedPriest(email: user.email, emailVerified: user.isEmailVerified) else {
            throw ParishBackendError.priestAccessRequired
        }
        email = user.email
        isEmailVerified = user.isEmailVerified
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

    private func bundledPrayerLibraryString() throws -> String {
        let value = try bundledPrayerLibrary()
        let data = try JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys])
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    private func mergedPrayerLibrary(saved: [String: Any]) throws -> [String: Any] {
        let defaults = try bundledPrayerLibrary()
        let defaultCategories = defaults["categories"] as? [[String: Any]] ?? []
        let savedCategories = saved["categories"] as? [[String: Any]] ?? []

        var mergedCategories: [[String: Any]] = defaultCategories.map { defaultCategory in
            let categoryID = defaultCategory["id"] as? String
            let savedCategory = savedCategories.first { ($0["id"] as? String) == categoryID }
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
            if let savedCategory { category.merge(savedCategory) { _, new in new } }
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

struct ParishContentNotificationResult {
    let sent: Int
    let failed: Int
    let pendingApple: Int
    let isServiceUnavailable: Bool

    init(sent: Int, failed: Int, pendingApple: Int) {
        self.sent = sent
        self.failed = failed
        self.pendingApple = pendingApple
        self.isServiceUnavailable = false
    }

    private init(isServiceUnavailable: Bool) {
        self.sent = 0
        self.failed = 0
        self.pendingApple = 0
        self.isServiceUnavailable = isServiceUnavailable
    }

    static let notRequired = ParishContentNotificationResult(isServiceUnavailable: false)
    static let unavailable = ParishContentNotificationResult(isServiceUnavailable: true)

    func message(savedMessage: String, language: ParishLanguage) -> String {
        if isServiceUnavailable {
            let note: String
            switch language {
            case .arabic: note = "تم حفظ المحتوى، لكن تعذّر الاتصال بخدمة الإشعارات. لم تتم إعادة المحاولة لتجنّب الإشعارات المكررة."
            case .french: note = "Le contenu est enregistré, mais le service de notification est inaccessible. Aucun nouvel essai n’a été effectué afin d’éviter les doublons."
            case .italian: note = "Il contenuto è stato salvato, ma il servizio di notifica non è raggiungibile. Nessun nuovo tentativo per evitare duplicati."
            case .english: note = "Content was saved, but the notification service could not be reached. No retry was made to avoid duplicate notifications."
            }
            return savedMessage + " " + note
        }

        var details: [String] = []
        if sent > 0 {
            switch language {
            case .arabic: details.append("تم إرسال إشعارات الهاتف: \(sent)")
            case .french: details.append("Notifications envoyées : \(sent)")
            case .italian: details.append("Notifiche inviate: \(sent)")
            case .english: details.append("Phone notifications sent: \(sent)")
            }
        }
        if failed > 0 {
            switch language {
            case .arabic: details.append("فشل الإرسال إلى \(failed) جهاز")
            case .french: details.append("Échec de l’envoi à \(failed) appareil(s)")
            case .italian: details.append("Invio non riuscito a \(failed) dispositivo/i")
            case .english: details.append("Delivery failed for \(failed) device(s)")
            }
        }
        if pendingApple > 0 {
            switch language {
            case .arabic: details.append("إعداد إشعارات iPhone قيد الانتظار: \(pendingApple)")
            case .french: details.append("Configuration des notifications iPhone en attente : \(pendingApple)")
            case .italian: details.append("Configurazione notifiche iPhone in attesa: \(pendingApple)")
            case .english: details.append("iPhone notification setup pending: \(pendingApple)")
            }
        }
        return details.isEmpty ? savedMessage : savedMessage + " " + details.joined(separator: " · ")
    }
}

struct ParishNotificationRecord: Identifiable {
    let id: String
    let category: String
    let section: String
    let title: String
    let body: String
    let createdAt: Date?
    let isRead: Bool
    let data: [String: String]
}

private enum ParishNotificationError: Error {
    case badgeSyncFailed
}

struct ParishPrayerAdminRecord: Identifiable {
    let id: String
    let userId: String
    let email: String
    let name: String
    let message: String
    let reply: String
    let status: String
    let createdAt: Date?
}

enum ParishBackendError: LocalizedError {
    case firebaseNotConfigured
    case signInRequired
    case emailVerificationRequired
    case prayerLibraryUnavailable
    case invalidPrayerLibrary
    case invalidPrayerRequest
    case prayerRequestsBlocked
    case priestAccessRequired
    case invalidPrayerReply
    case invalidSiteContent
    case invalidRegistration
    case invalidProfileName
    case policyAcceptanceRequired
    case accountDeletionIncomplete(String)

    var errorDescription: String? {
        switch self {
        case .firebaseNotConfigured:
            return "Firebase setup is pending. Add the parish iOS GoogleService-Info.plist locally to enable live content."
        case .signInRequired:
            return "Please sign in to view your prayer requests."
        case .emailVerificationRequired:
            return "Please verify your email address before viewing your prayer requests."
        case .prayerLibraryUnavailable:
            return "The bundled prayer library could not be found in this build."
        case .invalidPrayerLibrary:
            return "The bundled prayer library data is invalid."
        case .invalidPrayerRequest:
            return "Enter a prayer request of up to 5,000 characters."
        case .prayerRequestsBlocked:
            return "Your account is currently unable to submit prayer requests. Please contact the parish."
        case .priestAccessRequired:
            return "Only the verified parish priest can manage prayer requests."
        case .invalidPrayerReply:
            return "Enter a reply of up to 3,000 characters."
        case .invalidSiteContent:
            return "The content could not be saved. Check the editor data and try again."
        case .invalidRegistration:
            return "Enter a name, a valid email address, and a password of at least 6 characters."
        case .invalidProfileName:
            return "Enter a name of up to 80 characters."
        case .policyAcceptanceRequired:
            return "You must accept the Terms of Use and acknowledge the Privacy Policy to create an account."
        case .accountDeletionIncomplete(let detail):
            return "Account deletion is not complete. Some private records may already have been deleted, but your sign-in account may still exist. Sign in again if needed and retry account deletion. Details: \(detail)"
        }
    }
}
