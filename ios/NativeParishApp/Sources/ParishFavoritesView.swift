import SwiftUI

struct ParishFavoritesView: View {
    let language: ParishLanguage
    @EnvironmentObject private var favorites: ParishFavoritesStore
    @State private var selected: ParishFavoritePrayer?

    private func value(_ values: [String: String]) -> String {
        values[language.rawValue] ?? values["en"] ?? values.values.first ?? ""
    }

    private func favoriteSymbol(for kind: String) -> String {
        switch kind {
        case "rosary": return "hands.sparkles"
        case "announcement": return "megaphone.fill"
        case "parishLife": return "person.3.fill"
        case "mass": return "calendar"
        case "activity": return "figure.2"
        default: return "book.closed"
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if favorites.prayers.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "star")
                            .font(.system(size: 38))
                            .foregroundStyle(ParishPalette.gold)
                        Text(language == .arabic ? "لا توجد عناصر محفوظة بعد" :
                             language == .french ? "Aucun favori enregistré" :
                             language == .italian ? "Nessun preferito salvato" :
                             "No saved favorites yet")
                            .foregroundStyle(.white)
                        Text(language == .arabic ? "اضغط على النجمة في الصلاة أو القداس أو النشاط أو الإعلان أو محتوى حياة الرعية لحفظه هنا." :
                             language == .french ? "Touchez l’étoile d’une prière, d’une messe, d’une activité, d’une annonce ou d’un contenu paroissial pour l’enregistrer ici." :
                             language == .italian ? "Tocca la stella su una preghiera, una messa, un’attività, un avviso o un contenuto parrocchiale per salvarlo qui." :
                             "Tap the star on a prayer, Mass, activity, announcement, or Parish Life item to save it here.")
                            .font(.footnote)
                            .foregroundStyle(ParishPalette.muted)
                            .multilineTextAlignment(.center)
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(favorites.prayers) { prayer in
                            Button { selected = prayer } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack(spacing: 8) {
                                        Image(systemName: favoriteSymbol(for: prayer.kind))
                                            .foregroundStyle(ParishPalette.gold)
                                        Text(value(prayer.title)).font(.headline).foregroundStyle(.white)
                                    }
                                    Text(value(prayer.categoryTitle)).font(.caption).foregroundStyle(ParishPalette.muted)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 5)
                            }
                            .listRowBackground(ParishPalette.card)
                            .swipeActions {
                                Button(role: .destructive) {
                                    favorites.remove(prayer.id)
                                } label: {
                                    Label(language == .arabic ? "حذف" : language == .french ? "Supprimer" : language == .italian ? "Rimuovi" : "Remove", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .background(ParishPalette.background)
            .navigationTitle(language == .arabic ? "المفضلة" : language == .french ? "Favoris" : language == .italian ? "Preferiti" : "Favorites")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $selected) { prayer in
                NavigationStack {
                    ScrollView {
                        Text(value(prayer.text))
                            .font(.system(size: 17))
                            .lineSpacing(8)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, alignment: language.isRightToLeft ? .trailing : .leading)
                            .multilineTextAlignment(language.isRightToLeft ? .trailing : .leading)
                            .padding(20)
                    }
                    .background(ParishPalette.background.ignoresSafeArea())
                    .navigationTitle(value(prayer.title))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarTrailing) {
                            Button(language == .arabic ? "إغلاق" : language == .french ? "Fermer" : language == .italian ? "Chiudi" : "Close") { selected = nil }
                        }
                    }
                }
                .preferredColorScheme(.dark)
            }
        }
        .preferredColorScheme(.dark)
    }
}
