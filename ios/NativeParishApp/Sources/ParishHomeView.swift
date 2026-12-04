import SwiftUI
import UserNotifications

enum ParishPalette {
    static let background = Color(red: 16/255, green: 26/255, blue: 49/255)
    static let card = Color(red: 25/255, green: 39/255, blue: 66/255)
    static let gold = Color(red: 200/255, green: 169/255, blue: 106/255)
    static let muted = Color(red: 190/255, green: 197/255, blue: 210/255)
}

struct ParishHomeView: View {
    @EnvironmentObject private var appState: ParishAppState
    @EnvironmentObject private var backend: ParishBackend
    @EnvironmentObject private var pushManager: ParishPushManager
    @EnvironmentObject private var favoritesStore: ParishFavoritesStore
    @State private var showProfile = false
    @State private var showInbox = false
    @State private var showFavorites = false
    @State private var showNotificationSettings = false
    @State private var showPriestBoard = false
    @State private var showSettings = false

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    Text(appState.language == .arabic ? "اكتشف خدمات الرعية" :
                         appState.language == .french ? "Découvrez la vie de la paroisse" :
                         appState.language == .italian ? "Scopri la vita della parrocchia" :
                         "Explore parish life")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)

                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(ParishSection.allCases) { section in
                            Button {
                                appState.select(section)
                            } label: {
                                VStack(alignment: .leading, spacing: 14) {
                                    Image(systemName: section.symbol)
                                        .font(.system(size: 25, weight: .medium))
                                        .foregroundStyle(ParishPalette.gold)
                                    Text(section.title(for: appState.language))
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .multilineTextAlignment(.leading)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(16)
                                .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
                                .background(ParishPalette.card, in: RoundedRectangle(cornerRadius: 18))
                                .overlay(RoundedRectangle(cornerRadius: 18).stroke(ParishPalette.gold.opacity(0.18), lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .padding(.bottom, 28)
            }
            .background(ParishPalette.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: Binding(
                get: { appState.selectedSection != nil },
                set: { if !$0 { appState.selectedSection = nil } }
            )) {
                if let section = appState.selectedSection {
                    ParishSectionView(section: section, language: appState.language)
                }
            }
        }
        .environment(\.layoutDirection, appState.language.isRightToLeft ? .rightToLeft : .leftToRight)
        .environment(\.dynamicTypeSize, appState.textSize.dynamicTypeSize)
        .sheet(isPresented: $showProfile) {
            ParishAuthView()
                .environmentObject(appState)
                .environmentObject(backend)
                .environmentObject(pushManager)
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showInbox) {
            ParishNotificationInboxView(language: appState.language)
                .environmentObject(backend)
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showFavorites) {
            ParishFavoritesView(language: appState.language)
                .environmentObject(favoritesStore)
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showNotificationSettings) {
            ParishNotificationSettingsView(language: appState.language)
                .environmentObject(backend)
                .environmentObject(pushManager)
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showSettings) {
            ParishSettingsView(language: appState.language)
                .environmentObject(appState)
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showPriestBoard) {
            ParishPriestControlBoardView(language: appState.language)
                .environmentObject(backend)
                .environmentObject(appState)
                .preferredColorScheme(.dark)
        }
        .onAppear { clearAppBadge(); openPendingNotificationRoute() }
        .onReceive(NotificationCenter.default.publisher(for: .parishOpenSection)) { notification in
            guard let rawValue = notification.userInfo?["section"] as? String,
                  let section = ParishSection(rawValue: rawValue) else { return }
            appState.pendingMassDate = notification.userInfo?["massDate"] as? String
            appState.pendingMassID = notification.userInfo?["massId"] as? String
            UserDefaults.standard.removeObject(forKey: "parish.pendingNotificationRoute")
            appState.select(section)
        }
        .onChange(of: appState.selectedSection) { section in
            guard let section else { return }
            clearAppBadge()
            Task { try? await backend.markSectionNotificationsRead(for: section) }
        }
    }

    private func openPendingNotificationRoute() {
        guard let route = UserDefaults.standard.dictionary(forKey: "parish.pendingNotificationRoute"),
              let rawValue = route["section"] as? String,
              let section = ParishSection(rawValue: rawValue) else { return }
        appState.pendingMassDate = route["massDate"] as? String
        appState.pendingMassID = route["massId"] as? String
        UserDefaults.standard.removeObject(forKey: "parish.pendingNotificationRoute")
        appState.select(section)
    }

    private func clearAppBadge() {
        Task { try? await UNUserNotificationCenter.current().setBadgeCount(0) }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "cross.fill")
                .font(.system(size: 25, weight: .medium))
                .foregroundStyle(ParishPalette.gold)
                .frame(width: 54, height: 54)
                .background(ParishPalette.card, in: RoundedRectangle(cornerRadius: 16))
            VStack(alignment: .leading, spacing: 4) {
                Text("Notre-Dame-du-Secours")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                Text(appState.language == .arabic ? "رعية سيدة المعونات" :
                     appState.language == .french ? "Paroisse Notre-Dame-du-Secours" :
                     appState.language == .italian ? "Parrocchia Notre-Dame-du-Secours" :
                     "Parish community")
                    .font(.caption)
                    .foregroundStyle(ParishPalette.muted)
            }
            Spacer()
            Button { showFavorites = true } label: {
                Image(systemName: "star")
                    .font(.system(size: 23))
                    .foregroundStyle(ParishPalette.gold)
            }
            .accessibilityLabel(appState.language == .arabic ? "المفضلة" : appState.language == .french ? "Favoris" : appState.language == .italian ? "Preferiti" : "Favorites")
            Button { showNotificationSettings = true } label: {
                Image(systemName: "bell.badge")
                    .font(.system(size: 23))
                    .foregroundStyle(ParishPalette.gold)
            }
            .accessibilityLabel(appState.language == .arabic ? "إعدادات الإشعارات" : appState.language == .french ? "Paramètres des notifications" : appState.language == .italian ? "Impostazioni notifiche" : "Notification settings")
            Button { showInbox = true } label: {
                Image(systemName: "bell")
                    .font(.system(size: 23))
                    .foregroundStyle(ParishPalette.gold)
            }
            .accessibilityLabel("Notification inbox")
            if backend.isPriest {
                Button { showPriestBoard = true } label: {
                    Image(systemName: "person.badge.key.fill")
                        .font(.system(size: 23))
                        .foregroundStyle(ParishPalette.gold)
                }
                .accessibilityLabel(appState.language == .arabic ? "لوحة تحكم الكاهن" : appState.language == .french ? "Tableau du curé" : appState.language == .italian ? "Pannello del parroco" : "Priest Control Board")
            }
            Menu {
                Button {
                    showSettings = true
                } label: {
                    Label(
                        appState.language == .arabic ? "إعدادات التطبيق" : appState.language == .french ? "Paramètres de l’application" : appState.language == .italian ? "Impostazioni app" : "App settings",
                        systemImage: "textformat.size"
                    )
                }
                Divider()
                ForEach(ParishLanguage.allCases) { language in
                    Button {
                        appState.language = language
                    } label: {
                        if appState.language == language {
                            Label(language.displayName, systemImage: "checkmark")
                        } else {
                            Text(language.displayName)
                        }
                    }
                }
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 23))
                    .foregroundStyle(ParishPalette.gold)
            }
            .accessibilityLabel(appState.language == .arabic ? "الإعدادات واللغة" : appState.language == .french ? "Paramètres et langue" : appState.language == .italian ? "Impostazioni e lingua" : "Settings and language")
            Button { showProfile = true } label: {
                Image(systemName: "person.crop.circle")
                    .font(.system(size: 27))
                    .foregroundStyle(ParishPalette.gold)
            }
            .accessibilityLabel("Profile and sign in")
        }
        .padding(.vertical, 8)
    }


}

private struct ParishSectionView: View {
    let section: ParishSection
    let language: ParishLanguage
    @EnvironmentObject private var backend: ParishBackend
    @EnvironmentObject private var appState: ParishAppState
    @State private var notificationMassDate: String?
    @State private var notificationMassID: String?
    @State private var content: String?
    @State private var error: String?
    @State private var isLoading = false

    private var contentKey: String? {
        switch section {
        case .massSchedule: return "massSchedule"
        case .announcements: return "announcements"
        case .prayerLibrary: return "prayers"
        case .parishLife: return "parishLife"
        case .discoverFaith: return "faithContent"
        default: return nil
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Image(systemName: section.symbol)
                    .font(.system(size: 40))
                    .foregroundStyle(ParishPalette.gold)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 24)
                Text(section.title(for: language))
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                if section == .ourChurch {
                    ParishOurChurchView(language: language)
                } else if section == .bible {
                    ParishBibleView(language: language)
                } else if section == .rosary {
                    ParishRosaryView(language: language)
                } else if section == .prayerRequests {
                    if backend.isPriest {
                        ParishPrayerAdminView(language: language)
                    } else {
                        PrayerRequestsContentView(language: language)
                    }
                } else if section == .saintsCalendar {
                    ParishSaintsCalendarView(language: language)
                } else if section == .candle {
                    ParishCandleView(language: language)
                } else if isLoading {
                    ProgressView().tint(ParishPalette.gold).frame(maxWidth: .infinity)
                } else if let error {
                    Text(error).foregroundStyle(.orange).frame(maxWidth: .infinity)
                } else if let content {
                    if section == .prayerLibrary {
                        ParishPrayerLibraryView(json: content, language: language)
                    } else {
                        ParishStructuredContentView(
                            json: content,
                            section: section,
                            language: language,
                            initialMassDate: notificationMassDate,
                            initialMassID: notificationMassID
                        )
                    }
                } else if contentKey != nil || section == .prayerRequests {
                    Text("No published content was found for this section.")
                        .foregroundStyle(ParishPalette.muted)
                        .frame(maxWidth: .infinity)
                } else {
                    Text("This section is scheduled for the next native implementation stage.")
                        .foregroundStyle(ParishPalette.muted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(18)
        }
        .background(ParishPalette.background.ignoresSafeArea())
        .toolbarBackground(ParishPalette.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .task(id: section) { await loadContent() }
        .onAppear { consumePendingMassRoute() }
        .onChange(of: appState.pendingMassDate) { _ in consumePendingMassRoute() }
    }

    private func consumePendingMassRoute() {
        guard section == .massSchedule, let date = appState.pendingMassDate else { return }
        notificationMassDate = date
        notificationMassID = appState.pendingMassID
        appState.pendingMassDate = nil
        appState.pendingMassID = nil
    }

    @MainActor
    private func loadContent() async {
        guard contentKey != nil || section == .prayerRequests else { return }
        isLoading = true
        error = nil
        defer { isLoading = false }
        do {
            if section == .prayerRequests {
                content = try await backend.loadMyPrayerRequests()
            } else if let contentKey {
                content = try await backend.loadSiteContent(key: contentKey)
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
}

private struct ParishProfileView: View {
    @EnvironmentObject private var backend: ParishBackend
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var password = ""
    @State private var status: String?
    @State private var isWorking = false

    var body: some View {
        NavigationStack {
            Form {
                if let signedInEmail = backend.email {
                    Section("Account") {
                        Text(signedInEmail)
                        Label(backend.isEmailVerified ? "Email verified" : "Email not verified",
                              systemImage: backend.isEmailVerified ? "checkmark.seal.fill" : "exclamationmark.triangle")
                        Button("Sign out", role: .destructive) {
                            do { try backend.signOut() }
                            catch { status = error.localizedDescription }
                        }
                    }
                } else {
                    Section("Sign in") {
                        TextField("Email address", text: $email)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.emailAddress)
                            .autocorrectionDisabled()
                        SecureField("Password", text: $password)
                        Button(isWorking ? "Signing in…" : "Sign in") {
                            Task { await signIn() }
                        }
                        .disabled(isWorking || email.isEmpty || password.isEmpty)
                    }
                    Text("Use your existing parish account. Account registration and password recovery will be added in a later stage.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if let status { Text(status).foregroundStyle(.orange) }
            }
            .scrollContentBackground(.hidden)
            .background(ParishPalette.background)
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    @MainActor
    private func signIn() async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await backend.signIn(email: email.trimmingCharacters(in: .whitespacesAndNewlines), password: password)
            password = ""
            status = "Signed in."
        } catch {
            status = error.localizedDescription
        }
    }
}


private struct PrayerLibraryPayload: Decodable {
    let categories: [PrayerCategory]
}

private struct PrayerCategory: Decodable, Identifiable {
    let id: String
    let names: [String: String]
    let prayers: [PrayerEntry]
}

private struct PrayerEntry: Decodable, Identifiable {
    let id: String
    let title: [String: String]
    let text: [String: String]
}

private struct PrayerLibraryContentView: View {
    let json: String
    let language: ParishLanguage

    private var categories: [PrayerCategory] {
        guard let data = json.data(using: .utf8),
              let library = try? JSONDecoder().decode(PrayerLibraryPayload.self, from: data) else { return [] }
        return library.categories
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(categories) { category in
                DisclosureGroup {
                    ForEach(category.prayers) { prayer in
                        DisclosureGroup {
                            Text(prayer.text[language.rawValue] ?? prayer.text["en"] ?? "")
                                .font(.body)
                                .foregroundStyle(ParishPalette.muted)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 8)
                        } label: {
                            Text(prayer.title[language.rawValue] ?? prayer.title["en"] ?? prayer.id)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                        }
                        .tint(ParishPalette.gold)
                        .padding(.vertical, 5)
                    }
                } label: {
                    Text(category.names[language.rawValue] ?? category.names["en"] ?? category.id)
                        .font(.headline)
                        .foregroundStyle(ParishPalette.gold)
                }
                .tint(ParishPalette.gold)
                .padding(14)
                .background(ParishPalette.card, in: RoundedRectangle(cornerRadius: 14))
            }
            if categories.isEmpty {
                Text("The prayer library data could not be displayed.")
                    .foregroundStyle(ParishPalette.muted)
            }
        }    }
}


private struct PrayerRequestRecord: Decodable, Identifiable {
    let id: String
    let message: String?
    let reply: String?
    let status: String?
    let createdAt: String?
}

private struct PrayerRequestsContentView: View {
    let language: ParishLanguage
    @EnvironmentObject private var backend: ParishBackend
    @State private var message = ""
    @State private var requests: [PrayerRequestRecord] = []
    @State private var statusMessage = ""
    @State private var isLoading = false
    @State private var isSubmitting = false

    private var words: [String: String] {
        switch language {
        case .arabic:
            return ["hint": "اكتب طلب الصلاة هنا", "send": "إرسال طلب الصلاة", "mine": "طلباتي والردود", "empty": "لا توجد طلبات سابقة.", "reply": "رد كاهن الرعية", "sent": "تم إرسال طلب الصلاة.", "loading": "جارٍ التحميل…"]
        case .french:
            return ["hint": "Écrivez votre intention de prière ici", "send": "Envoyer l’intention", "mine": "Mes intentions et réponses", "empty": "Aucune intention précédente.", "reply": "Réponse du curé", "sent": "Votre intention a été envoyée.", "loading": "Chargement…"]
        case .italian:
            return ["hint": "Scrivi qui la tua intenzione di preghiera", "send": "Invia intenzione", "mine": "Le mie intenzioni e risposte", "empty": "Nessuna richiesta precedente.", "reply": "Risposta del parroco", "sent": "La tua intenzione è stata inviata.", "loading": "Caricamento…"]
        case .english:
            return ["hint": "Write your prayer request here", "send": "Send prayer request", "mine": "My requests and replies", "empty": "No previous requests.", "reply": "Parish priest's reply", "sent": "Your prayer request was sent.", "loading": "Loading…"]
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(words["hint"] ?? "")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ParishPalette.gold)
            TextEditor(text: $message)
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(minHeight: 130)
                .background(ParishPalette.card, in: RoundedRectangle(cornerRadius: 12))
                .foregroundStyle(.white)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(ParishPalette.gold.opacity(0.35), lineWidth: 1))
            Button {
                Task { await submit() }
            } label: {
                HStack {
                    if isSubmitting { ProgressView().tint(ParishPalette.background) }
                    Text(words["send"] ?? "")
                }
                .font(.subheadline.bold())
                .foregroundStyle(ParishPalette.background)
                .frame(maxWidth: .infinity)
                .padding(13)
                .background(ParishPalette.gold, in: RoundedRectangle(cornerRadius: 12))
            }
            .disabled(isSubmitting || message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            if !statusMessage.isEmpty {
                Text(statusMessage).font(.footnote).foregroundStyle(ParishPalette.muted)
            }

            Divider().overlay(ParishPalette.gold.opacity(0.35))
            Text(words["mine"] ?? "")
                .font(.headline)
                .foregroundStyle(ParishPalette.gold)

            if isLoading {
                ProgressView(words["loading"] ?? "").tint(ParishPalette.gold)
            } else if requests.isEmpty {
                Text(words["empty"] ?? "").font(.footnote).foregroundStyle(ParishPalette.muted)
            } else {
                ForEach(requests) { request in
                    VStack(alignment: .leading, spacing: 9) {
                        Text(request.message ?? "")
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if let reply = request.reply, !reply.isEmpty {
                            Text(words["reply"] ?? "")
                                .font(.caption.bold())
                                .foregroundStyle(ParishPalette.gold)
                            Text(reply)
                                .foregroundStyle(ParishPalette.muted)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(13)
                    .background(ParishPalette.card, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
        .task { await refresh() }
    }

    @MainActor
    private func refresh() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let json = try await backend.loadMyPrayerRequests()
            requests = try JSONDecoder().decode([PrayerRequestRecord].self, from: Data(json.utf8))
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    @MainActor
    private func submit() async {
        isSubmitting = true
        defer { isSubmitting = false }
        do {
            try await backend.submitPrayerRequest(message: message)
            message = ""
            statusMessage = words["sent"] ?? ""
            await refresh()
        } catch {
            statusMessage = error.localizedDescription
        }
    }
}


private struct ParishNotificationInboxView: View {
    let language: ParishLanguage
    @EnvironmentObject private var backend: ParishBackend
    @Environment(\.dismiss) private var dismiss
    private var notifications: [ParishNotificationRecord] { backend.notificationInbox }
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var isMarkingAll = false

    private var strings: [String: String] {
        switch language {
        case .arabic:
            return ["title": "الإشعارات", "empty": "لا توجد إشعارات بعد.", "loading": "جارٍ التحميل…", "close": "إغلاق", "retry": "إعادة المحاولة", "markAll": "تحديد الكل كمقروء"]
        case .french:
            return ["title": "Notifications", "empty": "Aucune notification pour le moment.", "loading": "Chargement…", "close": "Fermer", "retry": "Réessayer", "markAll": "Tout marquer comme lu"]
        case .italian:
            return ["title": "Notifiche", "empty": "Nessuna notifica al momento.", "loading": "Caricamento…", "close": "Chiudi", "retry": "Riprova", "markAll": "Segna tutte come lette"]
        case .english:
            return ["title": "Notifications", "empty": "No notifications yet.", "loading": "Loading…", "close": "Close", "retry": "Retry", "markAll": "Mark all as read"]
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView(strings["loading"] ?? "Loading…")
                        .tint(ParishPalette.gold)
                } else if let errorMessage {
                    VStack(spacing: 12) {
                        Text(errorMessage).foregroundStyle(.orange).multilineTextAlignment(.center)
                        Button(strings["retry"] ?? "Retry") { Task { await load() } }
                    }
                    .padding()
                } else if notifications.isEmpty {
                    Text(strings["empty"] ?? "No notifications yet.")
                        .foregroundStyle(ParishPalette.muted)
                } else {
                    List(notifications) { item in
                        Button {
                            Task { await open(item) }
                        } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Circle()
                                    .fill(item.isRead ? ParishPalette.muted.opacity(0.35) : ParishPalette.gold)
                                    .frame(width: 8, height: 8)
                                    .padding(.top, 6)
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(item.title)
                                        .font(.subheadline.weight(item.isRead ? .medium : .bold))
                                        .foregroundStyle(.white)
                                    Text(item.body)
                                        .font(.footnote)
                                        .foregroundStyle(ParishPalette.muted)
                                        .multilineTextAlignment(.leading)
                                    if let date = item.createdAt {
                                        Text(date.formatted(date: .abbreviated, time: .shortened))
                                            .font(.caption2)
                                            .foregroundStyle(ParishPalette.muted.opacity(0.8))
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 5)
                            .contentShape(Rectangle())
                        }
                        .listRowBackground(ParishPalette.card)
                        .buttonStyle(.plain)
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ParishPalette.background)
            .navigationTitle(strings["title"] ?? "Notifications")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(strings["markAll"] ?? "Mark all as read") { Task { await markAllAsRead() } }
                        .disabled(isMarkingAll || !notifications.contains(where: { !$0.isRead }))
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(strings["close"] ?? "Close") { dismiss() }
                }
            }
        }
        .task { await load() }
        .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    @MainActor
    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            _ = try await backend.loadNotificationInbox(limit: 50)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func markAllAsRead() async {
        let unreadIDs = notifications.filter { !$0.isRead }.map(\.id)
        guard !unreadIDs.isEmpty else { return }
        isMarkingAll = true
        defer { isMarkingAll = false }
        do {
            try await backend.markNotificationsRead(ids: unreadIDs)
            // The live inbox listener updates the displayed read state.
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func open(_ item: ParishNotificationRecord) async {
        if !item.isRead {
            try? await backend.markNotificationsRead(ids: [item.id])
        }
        dismiss()
        guard !item.section.isEmpty else { return }
        var route: [String: Any] = ["section": item.section]
        if let massDate = item.data["massDate"] ?? item.data["date"] {
            route["massDate"] = massDate
        }
        if let massID = item.data["massId"] {
            route["massId"] = massID
        }
        NotificationCenter.default.post(
            name: .parishOpenSection,
            object: nil,
            userInfo: route
        )
    }
}
