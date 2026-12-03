import SwiftUI

private enum ParishPalette {
    static let background = Color(red: 16/255, green: 26/255, blue: 49/255)
    static let card = Color(red: 25/255, green: 39/255, blue: 66/255)
    static let gold = Color(red: 200/255, green: 169/255, blue: 106/255)
    static let muted = Color(red: 190/255, green: 197/255, blue: 210/255)
}

struct ParishHomeView: View {
    @EnvironmentObject private var appState: ParishAppState
    @EnvironmentObject private var backend: ParishBackend
    @State private var showProfile = false

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    languagePicker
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
        .sheet(isPresented: $showProfile) {
            ParishAuthView()
                .environmentObject(appState)
                .preferredColorScheme(.dark)
        }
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
            Button { showProfile = true } label: {
                Image(systemName: "person.crop.circle")
                    .font(.system(size: 27))
                    .foregroundStyle(ParishPalette.gold)
            }
            .accessibilityLabel("Profile and sign in")
        }
        .padding(.vertical, 8)
    }

    private var languagePicker: some View {
        HStack(spacing: 8) {
            ForEach(ParishLanguage.allCases) { language in
                Button(language.displayName) {
                    appState.language = language
                }
                .font(.caption.weight(appState.language == language ? .bold : .medium))
                .foregroundStyle(appState.language == language ? ParishPalette.background : .white)
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .background(appState.language == language ? ParishPalette.gold : ParishPalette.card, in: Capsule())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ParishSectionView: View {
    let section: ParishSection
    let language: ParishLanguage
    @EnvironmentObject private var backend: ParishBackend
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
                if isLoading {
                    ProgressView().tint(ParishPalette.gold).frame(maxWidth: .infinity)
                } else if let error {
                    Text(error).foregroundStyle(.orange).frame(maxWidth: .infinity)
                } else if let content {
                    if section == .prayerLibrary {
                        PrayerLibraryContentView(json: content, language: language)
                    } else {
                        Text(content)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(ParishPalette.muted)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(ParishPalette.card, in: RoundedRectangle(cornerRadius: 12))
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
                ToolbarItem(placement: .topBarTrailing) {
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

    var displayName: String {
        names[PrayerLibraryContentView.currentLanguage] ?? names["en"] ?? id
    }
}

private struct PrayerEntry: Decodable, Identifiable {
    let id: String
    let title: [String: String]
    let text: [String: String]
}

private struct PrayerLibraryContentView: View {
    let json: String
    let language: ParishLanguage

    static var currentLanguage = "en"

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
        }
        .onAppear { Self.currentLanguage = language.rawValue }
    }
}
