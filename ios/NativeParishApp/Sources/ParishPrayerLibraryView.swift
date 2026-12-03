import Foundation
import SwiftUI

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

    var body: some View {
        Group {
            if let decoded {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(decoded.categories) { category in
                            categoryCard(category)
                        }
                    }
                    .padding(16)
                }
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "hands.sparkles")
                        .font(.system(size: 36))
                        .foregroundStyle(Color(red: 0.78, green: 0.66, blue: 0.42))
                    Text(language == .arabic ? "تعذّر تحميل مكتبة الصلاة" :
                         language == .french ? "Bibliothèque de prières indisponible" :
                         language == .italian ? "Biblioteca delle preghiere non disponibile" :
                         "Prayer library unavailable")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text(language == .arabic ? "تحقق من اتصالك وحاول مجدداً." :
                         language == .french ? "Vérifiez votre connexion et réessayez." :
                         language == .italian ? "Controlla la connessione e riprova." :
                         "Check your connection and try again.")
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

    private func categoryCard(_ category: ParishPrayerCategory) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(localized(category.names))
                .font(.headline.weight(.semibold))
                .foregroundStyle(Color(red: 0.90, green: 0.80, blue: 0.60))
            ForEach(category.prayers ?? []) { prayer in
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
}

private struct ParishPrayerDetailView: View {
    let prayer: ParishPrayerEntry
    let categoryID: String
    let categoryTitle: [String: String]
    let language: ParishLanguage
    @EnvironmentObject private var favorites: ParishFavoritesStore
    @Environment(\.dismiss) private var dismiss

    private var favoriteID: String {
        return "\(categoryID)|\(prayer.id)"
    }
    private var favorite: ParishFavoritePrayer {
        ParishFavoritePrayer(id: favoriteID, title: prayer.title ?? [:],
                             text: prayer.text ?? [:], categoryTitle: categoryTitle)
    }
    private var title: String { prayer.title?[language.rawValue] ?? prayer.title?["en"] ?? "" }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text(categoryTitle[language.rawValue] ?? categoryTitle["en"] ?? "")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color(red: 0.78, green: 0.66, blue: 0.42))
                        Spacer()
                        Button {
                            favorites.toggle(favorite)
                        } label: {
                            Label(
                                language == .arabic ? (favorites.contains(favoriteID) ? "إزالة من المفضلة" : "إضافة إلى المفضلة") :
                                language == .french ? (favorites.contains(favoriteID) ? "Retirer des favoris" : "Ajouter aux favoris") :
                                language == .italian ? (favorites.contains(favoriteID) ? "Rimuovi dai preferiti" : "Aggiungi ai preferiti") :
                                (favorites.contains(favoriteID) ? "Remove favorite" : "Add to favorites"),
                                systemImage: favorites.contains(favoriteID) ? "star.fill" : "star"
                            )
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color(red: 0.78, green: 0.66, blue: 0.42))
                        }
                    }
                    Text(prayer.text?[language.rawValue] ?? prayer.text?["en"] ?? "")
                        .font(.system(size: 17))
                        .lineSpacing(8)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, alignment: language.isRightToLeft ? .trailing : .leading)
                        .multilineTextAlignment(language.isRightToLeft ? .trailing : .leading)
                }
                .padding(20)
            }
            .background(Color(red: 16/255, green: 26/255, blue: 49/255).ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(language == .arabic ? "إغلاق" :
                           language == .french ? "Fermer" :
                           language == .italian ? "Chiudi" : "Close") {
                        dismiss()
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
