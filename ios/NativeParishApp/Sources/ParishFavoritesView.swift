import SwiftUI

struct ParishFavoritesView: View {
    let language: ParishLanguage
    @EnvironmentObject private var favorites: ParishFavoritesStore
    @State private var selected: ParishFavoritePrayer?

    private func value(_ values: [String: String]) -> String {
        values[language.rawValue] ?? values["en"] ?? values.values.first ?? ""
    }

    var body: some View {
        NavigationStack {
            Group {
                if favorites.prayers.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "star")
                            .font(.system(size: 38))
                            .foregroundStyle(ParishPalette.gold)
                        Text(language == .arabic ? "لا توجد صلوات محفوظة بعد" :
                             language == .french ? "Aucune prière enregistrée" :
                             language == .italian ? "Nessuna preghiera salvata" :
                             "No saved prayers yet")
                            .foregroundStyle(.white)
                        Text(language == .arabic ? "افتح مكتبة الصلاة واضغط على النجمة لحفظ الصلاة هنا." :
                             language == .french ? "Ouvrez la bibliothèque et touchez l’étoile pour enregistrer une prière ici." :
                             language == .italian ? "Apri la biblioteca e tocca la stella per salvare qui una preghiera." :
                             "Open the Prayer Library and tap the star to save a prayer here.")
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
                                        Image(systemName: prayer.kind == "rosary" ? "hands.sparkles" : "book.closed")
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
