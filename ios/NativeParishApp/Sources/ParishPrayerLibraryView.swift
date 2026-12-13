import AVFoundation
import Foundation
import SwiftUI
import UIKit

private struct ParishPrayerLibraryPayload: Decodable {
    let categories: [ParishPrayerCategory]
}

private struct ParishPrayerCategory: Decodable, Identifiable {
    let id: String
    let names: [String: String]?
    let prayers: [ParishPrayerEntry]?
}

private struct ParishPrayerEntry: Decodable, Identifiable {
    let id: String
    let title: [String: String]?
    let text: [String: String]?
}

struct ParishPrayerLibraryView: View {
    let json: String
    let language: ParishLanguage

    @EnvironmentObject private var favorites: ParishFavoritesStore
    @State private var selectedPrayer: ParishPrayerEntry?
    @State private var selectedCategoryTitle: [String: String] = [:]
    @State private var selectedCategoryID = ""
    @State private var decoded: ParishPrayerLibraryPayload?
    @State private var searchText = ""

    private var isArabic: Bool { language == .arabic }

    private var filteredCategories: [(category: ParishPrayerCategory, prayers: [ParishPrayerEntry])] {
        (decoded?.categories ?? []).compactMap { category in
            let prayers = category.prayers ?? []
            guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return (category, prayers)
            }
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let categoryMatches = localized(category.names).localizedCaseInsensitiveContains(query)
            let matchingPrayers = categoryMatches ? prayers : prayers.filter {
                localized($0.title).localizedCaseInsensitiveContains(query) ||
                localized($0.text).localizedCaseInsensitiveContains(query)
            }
            return matchingPrayers.isEmpty ? nil : (category, matchingPrayers)
        }
    }

    var body: some View {
        Group {
            if decoded != nil {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        searchField
                        ForEach(filteredCategories, id: \.category.id) { item in
                            categoryCard(item.category, prayers: item.prayers)
                        }
                        if filteredCategories.isEmpty {
                            Text(copy("لا توجد نتائج", "Aucun résultat", "Nessun risultato", "No results found"))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 28)
                        }
                    }
                    .padding(16)
                }
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "hands.sparkles")
                        .font(.system(size: 36))
                        .foregroundStyle(Color(red: 0.78, green: 0.66, blue: 0.42))
                    Text(copy("تعذّر تحميل مكتبة الصلاة", "Bibliothèque de prières indisponible", "Biblioteca delle preghiere non disponibile", "Prayer library unavailable"))
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text(copy("تحقق من اتصالك وحاول مجدداً.", "Vérifiez votre connexion et réessayez.", "Controlla la connessione e riprova.", "Check your connection and try again."))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)
            }
        }
        .task(id: json) {
            decoded = try? JSONDecoder().decode(ParishPrayerLibraryPayload.self, from: Data(json.utf8))
        }
        .sheet(item: $selectedPrayer) { prayer in
            ParishPrayerDetailView(prayer: prayer, categoryID: selectedCategoryID, categoryTitle: selectedCategoryTitle, language: language)
                .environmentObject(favorites)
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(copy("ابحث في الصلوات...", "Rechercher une prière...", "Cerca una preghiera...", "Search prayers..."), text: $searchText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .foregroundStyle(.white)
                .multilineTextAlignment(isArabic ? .trailing : .leading)
            if !searchText.isEmpty {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .accessibilityLabel(copy("مسح البحث", "Effacer la recherche", "Cancella ricerca", "Clear search"))
            }
        }
        .padding(13)
        .background(Color(red: 0.10, green: 0.16, blue: 0.25), in: RoundedRectangle(cornerRadius: 12))
    }

    private func categoryCard(_ category: ParishPrayerCategory, prayers: [ParishPrayerEntry]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(localized(category.names))
                .font(.headline.weight(.semibold))
                .foregroundStyle(Color(red: 0.90, green: 0.80, blue: 0.60))
            ForEach(prayers) { prayer in
                Button {
                    selectedCategoryTitle = category.names ?? [:]
                    selectedCategoryID = category.id
                    selectedPrayer = prayer
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "book.closed")
                            .foregroundStyle(Color(red: 0.78, green: 0.66, blue: 0.42))
                        Text(localized(prayer.title))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.forward")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(12)
                    .background(Color(red: 0.10, green: 0.16, blue: 0.25), in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 0.10, green: 0.15, blue: 0.24), in: RoundedRectangle(cornerRadius: 16))
    }

    private func localized(_ values: [String: String]?) -> String {
        guard let values else { return "" }
        return values[language.rawValue] ?? values["en"] ?? values.values.first ?? ""
    }

    private func copy(_ ar: String, _ fr: String, _ it: String, _ en: String) -> String {
        switch language {
        case .arabic: return ar
        case .french: return fr
        case .italian: return it
        default: return en
        }
    }
}

private struct ParishPrayerDetailView: View {
    let prayer: ParishPrayerEntry
    let categoryID: String
    let categoryTitle: [String: String]
    let language: ParishLanguage

    @EnvironmentObject private var favorites: ParishFavoritesStore
    @Environment(\.dismiss) private var dismiss
    @State private var fontSize: CGFloat = 17
    @State private var copied = false
    @State private var synthesizer = AVSpeechSynthesizer()

    private var favoriteID: String { "\(categoryID)|\(prayer.id)" }
    private var favorite: ParishFavoritePrayer {
        ParishFavoritePrayer(id: favoriteID, title: prayer.title ?? [:],
                             text: prayer.text ?? [:], categoryTitle: categoryTitle)
    }
    private var title: String { localized(prayer.title) }
    private var prayerText: String { localized(prayer.text) }
    private var isArabic: Bool { language == .arabic }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Text(localized(categoryTitle))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color(red: 0.78, green: 0.66, blue: 0.42))
                        Spacer()
                        Button { favorites.toggle(favorite) } label: {
                            Label(
                                copy(favorites.contains(favoriteID) ? "إزالة من المفضلة" : "إضافة إلى المفضلة",
                                     favorites.contains(favoriteID) ? "Retirer des favoris" : "Ajouter aux favoris",
                                     favorites.contains(favoriteID) ? "Rimuovi dai preferiti" : "Aggiungi ai preferiti",
                                     favorites.contains(favoriteID) ? "Remove favorite" : "Add to favorites"),
                                systemImage: favorites.contains(favoriteID) ? "star.fill" : "star"
                            )
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color(red: 0.78, green: 0.66, blue: 0.42))
                        }
                    }

                    HStack(spacing: 12) {
                        Button {
                            UIPasteboard.general.string = prayerText
                            copied = true
                        } label: {
                            Label(copied ? copy("تم النسخ", "Copié", "Copiato", "Copied") : copy("نسخ", "Copier", "Copia", "Copy"),
                                  systemImage: copied ? "checkmark" : "doc.on.doc")
                        }
                        ShareLink(item: prayerText) {
                            Label(copy("مشاركة", "Partager", "Condividi", "Share"), systemImage: "square.and.arrow.up")
                        }
                        Spacer(minLength: 4)
                    }
                    .font(.subheadline.weight(.medium))
                    .tint(Color(red: 0.88, green: 0.76, blue: 0.54))

                    HStack(spacing: 16) {
                        Button {
                            fontSize = max(14, fontSize - 1)
                        } label: {
                            Label(copy("تصغير الخط", "Réduire", "Riduci", "Smaller"), systemImage: "minus.magnifyingglass")
                        }
                        Text("A  \(Int(fontSize))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Button {
                            fontSize = min(28, fontSize + 1)
                        } label: {
                            Label(copy("تكبير الخط", "Agrandir", "Ingrandisci", "Larger"), systemImage: "plus.magnifyingglass")
                        }
                    }
                    .font(.caption.weight(.medium))
                    .tint(Color(red: 0.88, green: 0.76, blue: 0.54))

                    HStack(spacing: 14) {
                        Button {
                            synthesizer.stopSpeaking(at: .immediate)
                            let utterance = AVSpeechUtterance(string: prayerText)
                            utterance.voice = AVSpeechSynthesisVoice(language: speechLanguageCode)
                            utterance.rate = AVSpeechUtteranceDefaultSpeechRate
                            synthesizer.speak(utterance)
                        } label: {
                            Label(copy("استمع إلى الصلاة", "Écouter", "Ascolta", "Listen"), systemImage: "play.fill")
                        }
                        Button {
                            _ = synthesizer.pauseSpeaking(at: .word)
                        } label: {
                            Label(copy("إيقاف مؤقت", "Pause", "Pausa", "Pause"), systemImage: "pause.fill")
                        }
                        Button {
                            _ = synthesizer.continueSpeaking()
                        } label: {
                            Label(copy("متابعة", "Reprendre", "Riprendi", "Resume"), systemImage: "playpause.fill")
                        }
                        Button {
                            synthesizer.stopSpeaking(at: .immediate)
                        } label: {
                            Label(copy("إيقاف", "Arrêter", "Ferma", "Stop"), systemImage: "stop.fill")
                        }
                    }
                    .font(.subheadline.weight(.medium))
                    .tint(Color(red: 0.88, green: 0.76, blue: 0.54))

                    Text(prayerText)
                        .font(.system(size: fontSize))
                        .lineSpacing(8)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, alignment: isArabic ? .trailing : .leading)
                        .multilineTextAlignment(isArabic ? .trailing : .leading)
                        .textSelection(.enabled)
                }
                .padding(20)
            }
            .background(Color(red: 16/255, green: 26/255, blue: 49/255).ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(copy("إغلاق", "Fermer", "Chiudi", "Close")) {
                        synthesizer.stopSpeaking(at: .immediate)
                        dismiss()
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .onDisappear { synthesizer.stopSpeaking(at: .immediate) }
    }

    private var speechLanguageCode: String {
        switch language {
        case .arabic: return "ar"
        case .french: return "fr-FR"
        case .italian: return "it-IT"
        default: return "en-US"
        }
    }

    private func localized(_ values: [String: String]?) -> String {
        guard let values else { return "" }
        return values[language.rawValue] ?? values["en"] ?? values.values.first ?? ""
    }

    private func copy(_ ar: String, _ fr: String, _ it: String, _ en: String) -> String {
        switch language {
        case .arabic: return ar
        case .french: return fr
        case .italian: return it
        default: return en
        }
    }
}
