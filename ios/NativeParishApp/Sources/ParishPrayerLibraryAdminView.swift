import SwiftUI

struct ParishPrayerLibraryAdminView: View {
    let language: ParishLanguage
    @EnvironmentObject private var backend: ParishBackend
    @State private var payload: [String: Any] = [:]
    @State private var categories: [[String: Any]] = []
    @State private var selectedCategoryID = ""
    @State private var selectedPrayerID = ""
    @State private var isLoading = false
    @State private var isSaving = false
    @State private var loaded = false
    @State private var status = ""

    private let languageCodes = ["ar", "fr", "it", "en"]

    private var words: [String: String] {
        switch language {
        case .arabic:
            return ["title":"إدارة مكتبة الصلوات","category":"القسم","prayer":"الصلاة / المقال","addCategory":"إضافة قسم","addPrayer":"إضافة صلاة","deleteCategory":"حذف القسم","deletePrayer":"حذف الصلاة","categoryName":"اسم القسم","prayerTitle":"عنوان الصلاة","prayerText":"نص الصلاة","ar":"العربية","fr":"الفرنسية","it":"الإيطالية","en":"الإنجليزية","save":"حفظ التغييرات","loading":"جارٍ تحميل مكتبة الصلوات…","saved":"تم حفظ مكتبة الصلوات.","emptyCategories":"لا توجد أقسام. أضف قسماً للبدء.","emptyPrayers":"لا توجد صلوات في هذا القسم. أضف صلاة جديدة.","hint":"يمكنك إدارة الأقسام والصلوات وتعديل الأسماء والعناوين والنصوص باللغات الأربع.","confirmCategory":"هل تريد حذف هذا القسم وكل الصلوات التابعة له؟","confirmPrayer":"هل تريد حذف هذه الصلاة؟"]
        case .french:
            return ["title":"Gérer la bibliothèque de prières","category":"Catégorie","prayer":"Prière / article","addCategory":"Ajouter une catégorie","addPrayer":"Ajouter une prière","deleteCategory":"Supprimer la catégorie","deletePrayer":"Supprimer la prière","categoryName":"Nom de la catégorie","prayerTitle":"Titre de la prière","prayerText":"Texte de la prière","ar":"Arabe","fr":"Français","it":"Italien","en":"Anglais","save":"Enregistrer les modifications","loading":"Chargement de la bibliothèque…","saved":"Bibliothèque de prières enregistrée.","emptyCategories":"Aucune catégorie. Ajoutez une catégorie pour commencer.","emptyPrayers":"Aucune prière dans cette catégorie. Ajoutez-en une.","hint":"Gérez les catégories et les prières, puis modifiez les noms, titres et textes dans les quatre langues.","confirmCategory":"Supprimer cette catégorie et toutes ses prières ?","confirmPrayer":"Supprimer cette prière ?"]
        case .italian:
            return ["title":"Gestisci la biblioteca delle preghiere","category":"Categoria","prayer":"Preghiera / articolo","addCategory":"Aggiungi categoria","addPrayer":"Aggiungi preghiera","deleteCategory":"Elimina categoria","deletePrayer":"Elimina preghiera","categoryName":"Nome della categoria","prayerTitle":"Titolo della preghiera","prayerText":"Testo della preghiera","ar":"Arabo","fr":"Francese","it":"Italiano","en":"Inglese","save":"Salva modifiche","loading":"Caricamento della biblioteca…","saved":"Biblioteca delle preghiere salvata.","emptyCategories":"Nessuna categoria. Aggiungi una categoria per iniziare.","emptyPrayers":"Nessuna preghiera in questa categoria. Aggiungine una.","hint":"Gestisci categorie e preghiere e modifica nomi, titoli e testi nelle quattro lingue.","confirmCategory":"Eliminare questa categoria e tutte le sue preghiere?","confirmPrayer":"Eliminare questa preghiera?"]
        case .english:
            return ["title":"Manage Prayer Library","category":"Category","prayer":"Prayer / article","addCategory":"Add category","addPrayer":"Add prayer","deleteCategory":"Delete category","deletePrayer":"Delete prayer","categoryName":"Category name","prayerTitle":"Prayer title","prayerText":"Prayer text","ar":"Arabic","fr":"French","it":"Italian","en":"English","save":"Save changes","loading":"Loading Prayer Library…","saved":"Prayer Library saved.","emptyCategories":"There are no categories. Add a category to begin.","emptyPrayers":"There are no prayers in this category. Add a prayer.","hint":"Manage categories and prayers, and edit names, titles and texts in all four languages.","confirmCategory":"Delete this category and all its prayers?","confirmPrayer":"Delete this prayer?"]
        }
    }

    private var categoryIndex: Int? {
        categories.firstIndex { ($0["id"] as? String) == selectedCategoryID }
    }

    private var prayers: [[String: Any]] {
        guard let index = categoryIndex else { return [] }
        return categories[index]["prayers"] as? [[String: Any]] ?? []
    }

    private var prayerIndex: Int? {
        prayers.firstIndex { ($0["id"] as? String) == selectedPrayerID }
    }

    var body: some View {
        Form {
            Section {
                Text(words["hint"] ?? "").font(.footnote).foregroundStyle(.secondary)
                if categories.isEmpty {
                    Text(words["emptyCategories"] ?? "").foregroundStyle(.secondary)
                } else {
                    Picker(words["category"] ?? "", selection: $selectedCategoryID) {
                        ForEach(categories, id: \.selfID) { category in
                            Text(localized(category["names"] as? [String: String] ?? [:]))
                                .tag(category["id"] as? String ?? "")
                        }
                    }
                    .onChange(of: selectedCategoryID) { _ in
                        selectedPrayerID = firstPrayerID
                    }
                }
                Button { addCategory() } label: {
                    Label(words["addCategory"] ?? "", systemImage: "folder.badge.plus")
                }
            }

            if let categoryIndex {
                Section {
                    ForEach(languageCodes, id: \.self) { code in
                        TextField("\(words["categoryName"] ?? "") — \(words[code] ?? code)",
                                  text: categoryStringBinding(categoryIndex: categoryIndex, code: code))
                    }
                    Button(role: .destructive) {
                        deleteSelectedCategory()
                    } label: {
                        Label(words["deleteCategory"] ?? "", systemImage: "trash")
                    }
                }

                Section {
                    if prayers.isEmpty {
                        Text(words["emptyPrayers"] ?? "").foregroundStyle(.secondary)
                    } else {
                        Picker(words["prayer"] ?? "", selection: $selectedPrayerID) {
                            ForEach(prayers, id: \.selfID) { prayer in
                                Text(localized(prayer["title"] as? [String: String] ?? [:]))
                                    .tag(prayer["id"] as? String ?? "")
                            }
                        }
                    }
                    Button { addPrayer() } label: {
                        Label(words["addPrayer"] ?? "", systemImage: "plus.circle.fill")
                    }
                }

                if let prayerIndex {
                    Section {
                        ForEach(languageCodes, id: \.self) { code in
                            TextField("\(words["prayerTitle"] ?? "") — \(words[code] ?? code)",
                                      text: prayerStringBinding(prayerIndex: prayerIndex, group: "title", code: code))
                        }
                    }
                    Section {
                        ForEach(languageCodes, id: \.self) { code in
                            VStack(alignment: .leading, spacing: 5) {
                                Text("\(words["prayerText"] ?? "") — \(words[code] ?? code)")
                                    .font(.caption).foregroundStyle(.secondary)
                                TextEditor(text: prayerStringBinding(prayerIndex: prayerIndex, group: "text", code: code))
                                    .frame(minHeight: 120)
                            }
                        }
                    }
                    Section {
                        Button(role: .destructive) {
                            deleteSelectedPrayer()
                        } label: {
                            Label(words["deletePrayer"] ?? "", systemImage: "trash")
                        }
                    }
                }
            }

            if isLoading {
                Section { ProgressView(words["loading"] ?? "").tint(ParishPalette.gold) }
            }
            if !status.isEmpty {
                Section {
                    Text(status).font(.footnote)
                        .foregroundStyle(status == words["saved"] ? .green : .orange)
                }
            }
            Section {
                Button {
                    Task { await save() }
                } label: {
                    HStack {
                        Spacer()
                        if isSaving { ProgressView().tint(ParishPalette.background) }
                        Text(words["save"] ?? "")
                        Spacer()
                    }
                }
                .disabled(isSaving || isLoading || !loaded)
            }
        }
        .scrollContentBackground(.hidden)
        .background(ParishPalette.background)
        .navigationTitle(words["title"] ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    private var firstPrayerID: String {
        (categories.first(where: { ($0["id"] as? String) == selectedCategoryID })?["prayers"] as? [[String: Any]])?.first?["id"] as? String ?? ""
    }

    private func localized(_ values: [String: String]) -> String {
        values[language.rawValue] ?? values["en"] ?? values["ar"] ?? values.values.first ?? ""
    }

    private func categoryStringBinding(categoryIndex: Int, code: String) -> Binding<String> {
        Binding(
            get: {
                let names = categories[categoryIndex]["names"] as? [String: String] ?? [:]
                return names[code] ?? ""
            },
            set: { value in
                var names = categories[categoryIndex]["names"] as? [String: String] ?? [:]
                names[code] = value
                categories[categoryIndex]["names"] = names
                status = ""
            }
        )
    }

    private func prayerStringBinding(prayerIndex: Int, group: String, code: String) -> Binding<String> {
        Binding(
            get: {
                guard let categoryIndex else { return "" }
                let list = categories[categoryIndex]["prayers"] as? [[String: Any]] ?? []
                guard list.indices.contains(prayerIndex) else { return "" }
                let values = list[prayerIndex][group] as? [String: String] ?? [:]
                return values[code] ?? ""
            },
            set: { value in
                guard let categoryIndex else { return }
                var list = categories[categoryIndex]["prayers"] as? [[String: Any]] ?? []
                guard list.indices.contains(prayerIndex) else { return }
                var values = list[prayerIndex][group] as? [String: String] ?? [:]
                values[code] = value
                list[prayerIndex][group] = values
                categories[categoryIndex]["prayers"] = list
                status = ""
            }
        )
    }

    private func addCategory() {
        let id = "category-\(UUID().uuidString)"
        categories.append([
            "id": id,
            "names": ["ar": "قسم جديد", "fr": "Nouvelle catégorie", "it": "Nuova categoria", "en": "New Category"],
            "prayers": [[String: Any]]()
        ])
        selectedCategoryID = id
        selectedPrayerID = ""
        status = ""
    }

    private func addPrayer() {
        guard let categoryIndex else { return }
        let id = "prayer-\(UUID().uuidString)"
        var list = categories[categoryIndex]["prayers"] as? [[String: Any]] ?? []
        list.append([
            "id": id,
            "title": ["ar": "", "fr": "", "it": "", "en": ""],
            "text": ["ar": "", "fr": "", "it": "", "en": ""],
            "audio": ["ar": NSNull(), "fr": NSNull(), "it": NSNull(), "en": NSNull()]
        ])
        categories[categoryIndex]["prayers"] = list
        selectedPrayerID = id
        status = ""
    }

    private func deleteSelectedCategory() {
        guard let index = categoryIndex else { return }
        categories.remove(at: index)
        selectedCategoryID = categories.first?["id"] as? String ?? ""
        selectedPrayerID = firstPrayerID
        status = ""
    }

    private func deleteSelectedPrayer() {
        guard let categoryIndex, let prayerIndex else { return }
        var list = categories[categoryIndex]["prayers"] as? [[String: Any]] ?? []
        list.remove(at: prayerIndex)
        categories[categoryIndex]["prayers"] = list
        selectedPrayerID = list.first?["id"] as? String ?? ""
        status = ""
    }

    @MainActor
    private func load() async {
        guard backend.isPriest else { status = "Priest access required."; return }
        isLoading = true
        defer { isLoading = false }
        do {
            var raw = try await backend.loadSiteContent(key: "prayers")
            if raw == nil, let url = Bundle.main.url(forResource: "prayers", withExtension: "json") {
                raw = try String(contentsOf: url, encoding: .utf8)
            }
            guard let raw, let data = raw.data(using: .utf8),
                  let decoded = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw ParishBackendError.invalidPrayerLibrary
            }
            payload = decoded
            categories = decoded["categories"] as? [[String: Any]] ?? []
            selectedCategoryID = categories.first?["id"] as? String ?? ""
            selectedPrayerID = firstPrayerID
            loaded = true
        } catch {
            status = error.localizedDescription
        }
    }

    @MainActor
    private func save() async {
        guard backend.isPriest else { status = "Priest access required."; return }
        isSaving = true
        defer { isSaving = false }
        do {
            payload["categories"] = categories
            let data = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
            guard let json = String(data: data, encoding: .utf8) else {
                throw ParishBackendError.invalidSiteContent
            }
            try await backend.saveSiteContent(key: "prayers", json: json)
            status = words["saved"] ?? "Saved."
        } catch {
            status = error.localizedDescription
        }
    }
}

private extension Dictionary where Key == String, Value == Any {
    var selfID: String { self["id"] as? String ?? UUID().uuidString }
}
