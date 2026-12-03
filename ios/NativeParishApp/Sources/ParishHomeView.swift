import SwiftUI

private enum ParishPalette {
    static let background = Color(red: 16/255, green: 26/255, blue: 49/255)
    static let card = Color(red: 25/255, green: 39/255, blue: 66/255)
    static let gold = Color(red: 200/255, green: 169/255, blue: 106/255)
    static let muted = Color(red: 190/255, green: 197/255, blue: 210/255)
}

struct ParishHomeView: View {
    @EnvironmentObject private var appState: ParishAppState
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
                    ParishSectionPlaceholder(section: section, language: appState.language)
                }
            }
        }
        .environment(\.layoutDirection, appState.language.isRightToLeft ? .rightToLeft : .leftToRight)
        .sheet(isPresented: $showProfile) {
            ParishAuthView()
                .environmentObject(appState)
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
            Button {
                showProfile = true
            } label: {
                Image(systemName: "person.crop.circle")
                    .font(.system(size: 25))
                    .foregroundStyle(ParishPalette.gold)
                    .frame(width: 44, height: 44)
                    .background(ParishPalette.card, in: Circle())
            }
            .accessibilityLabel(appState.language == .arabic ? "الملف الشخصي" : "Profile")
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

private struct ParishSectionPlaceholder: View {
    let section: ParishSection
    let language: ParishLanguage

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: section.symbol)
                .font(.system(size: 42))
                .foregroundStyle(ParishPalette.gold)
            Text(section.title(for: language))
                .font(.title2.bold())
                .foregroundStyle(.white)
            Text(language == .arabic ? "سيتم ربط هذا القسم بمحتوى الرعية الحالي في المرحلة التالية." :
                 language == .french ? "Cette section sera reliée au contenu actuel de la paroisse à l’étape suivante." :
                 language == .italian ? "Questa sezione sarà collegata ai contenuti attuali della parrocchia nella fase successiva." :
                 "This section will be connected to the existing parish content in the next stage.")
                .multilineTextAlignment(.center)
                .foregroundStyle(ParishPalette.muted)
                .padding(.horizontal, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ParishPalette.background.ignoresSafeArea())
        .toolbarBackground(ParishPalette.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }
}

#Preview {
    ParishHomeView().environmentObject(ParishAppState())
}
