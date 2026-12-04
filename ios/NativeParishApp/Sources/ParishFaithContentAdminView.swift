import Foundation
import SwiftUI

struct ParishFaithContentAdminView: View {
    let language: ParishLanguage
    @EnvironmentObject private var backend: ParishBackend
    @State private var payload: [String: Any] = [:]
    @State private var selectedLanguage = "ar"
    @State private var isLoading = false
    @State private var isSaving = false
    @State private var loaded = false
    @State private var status = ""

    private let languageCodes = ["ar", "fr", "it", "en"]

    private var labels: [String: String] {
        switch language {
        case .arabic:
            return ["title":"إدارة اكتشف إيماننا","language":"لغة المحتوى","pageTitle":"عنوان الصفحة","intro":"المقدمة","sections":"المواضيع","sectionTitle":"عنوان الموضوع","sectionText":"نص الموضوع","add":"إضافة موضوع","delete":"حذف الموضوع","save":"حفظ التغييرات","loading":"جارٍ تحميل المحتوى…","saved":"تم حفظ محتوى اكتشف إيماننا.","empty":"لا توجد مواضيع لهذه اللغة بعد."]
        case .french:
            return ["title":"Gérer Découvrir notre foi","language":"Langue du contenu","pageTitle":"Titre de la page","intro":"Introduction","sections":"Sujets","sectionTitle":"Titre du sujet","sectionText":"Texte du sujet","add":"Ajouter un sujet","delete":"Supprimer le sujet","save":"Enregistrer les modifications","loading":"Chargement du contenu…","saved":"Le contenu a été enregistré.","empty":"Aucun sujet pour cette langue."]
        case .italian:
            return ["title":"Gestisci Scopri la nostra fede","language":"Lingua del contenuto","pageTitle":"Titolo della pagina","intro":"Introduzione","sections":"Argomenti","sectionTitle":"Titolo dell’argomento","sectionText":"Testo dell’argomento","add":"Aggiungi argomento","delete":"Elimina argomento","save":"Salva modifiche","loading":"Caricamento contenuto…","saved":"Contenuto salvato.","empty":"Nessun argomento per questa lingua."]
        case .english:
            return ["title":"Manage Discover Our Faith","language":"Content language","pageTitle":"Page title","intro":"Introduction","sections":"Topics","sectionTitle":"Topic title","sectionText":"Topic text","add":"Add topic","delete":"Delete topic","save":"Save changes","loading":"Loading content…","saved":"Discover Our Faith content saved.","empty":"There are no topics for this language yet."]
        }
    }

    private var languageNames: [String: String] {
        ["ar":"العربية", "fr":"Français", "it":"Italiano", "en":"English"]
    }

    private var current: [String: Any] {
        payload[selectedLanguage] as? [String: Any] ?? [:]
    }

    private var sections: [[String: Any]] {
        current["sections"] as? [[String: Any]] ?? []
    }

    var body: some View {
        Form {
            Section {
                Picker(labels["language"] ?? "Language", selection: $selectedLanguage) {
                    ForEach(languageCodes, id: \.self) { code in
                        Text(languageNames[code] ?? code.uppercased()).tag(code)
                    }
                }
                TextField(labels["pageTitle"] ?? "Page title", text: field("title"))
                VStack(alignment: .leading, spacing: 6) {
                    Text(labels["intro"] ?? "Introduction").font(.caption).foregroundStyle(.secondary)
                    TextEditor(text: field("intro")).frame(minHeight: 100)
                }
            }

            Section(labels["sections"] ?? "Topics") {
                if sections.isEmpty {
                    Text(labels["empty"] ?? "").foregroundStyle(.secondary)
                }
                ForEach(sections.indices, id: \.self) { index in
                    VStack(alignment: .leading, spacing: 8) {
                        TextField(labels["sectionTitle"] ?? "Topic title", text: sectionField(index, "title"))
                        VStack(alignment: .leading, spacing: 5) {
                            Text(labels["sectionText"] ?? "Topic text").font(.caption).foregroundStyle(.secondary)
                            TextEditor(text: sectionField(index, "text")).frame(minHeight: 130)
                        }
                        Button(role: .destructive) {
                            removeSection(at: index)
                        } label: {
                            Label(labels["delete"] ?? "Delete", systemImage: "trash")
                        }
                    }
                    .padding(.vertical, 5)
                }
                Button {
                    addSection()
                } label: {
                    Label(labels["add"] ?? "Add topic", systemImage: "plus.circle.fill")
                }
            }

            if isLoading {
                Section { ProgressView(labels["loading"] ?? "").tint(ParishPalette.gold) }
            }
            if !status.isEmpty {
                Section { Text(status).font(.footnote).foregroundStyle(status == labels["saved"] ? .green : .orange) }
            }
            Section {
                Button {
                    Task { await save() }
                } label: {
                    HStack {
                        Spacer()
                        if isSaving { ProgressView().tint(ParishPalette.background) }
                        Text(labels["save"] ?? "Save changes")
                        Spacer()
                    }
                }
                .disabled(!loaded || isLoading || isSaving)
            }
        }
        .scrollContentBackground(.hidden)
        .background(ParishPalette.background)
        .navigationTitle(labels["title"] ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    private func field(_ key: String) -> Binding<String> {
        Binding(
            get: { current[key] as? String ?? "" },
            set: { value in
                var updated = current
                updated[key] = value
                payload[selectedLanguage] = updated
                status = ""
            }
        )
    }

    private func sectionField(_ index: Int, _ key: String) -> Binding<String> {
        Binding(
            get: {
                guard sections.indices.contains(index) else { return "" }
                return sections[index][key] as? String ?? ""
            },
            set: { value in
                guard sections.indices.contains(index) else { return }
                var updated = current
                var rows = sections
                rows[index][key] = value
                updated["sections"] = rows
                payload[selectedLanguage] = updated
                status = ""
            }
        )
    }

    private func addSection() {
        var updated = current
        var rows = sections
        rows.append(["title": "", "text": ""])
        updated["sections"] = rows
        payload[selectedLanguage] = updated
        status = ""
    }

    private func removeSection(at index: Int) {
        guard sections.indices.contains(index) else { return }
        var updated = current
        var rows = sections
        rows.remove(at: index)
        updated["sections"] = rows
        payload[selectedLanguage] = updated
        status = ""
    }

    @MainActor
    private func load() async {
        guard backend.isPriest else {
            status = "Only the verified parish priest can manage this content."
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            if let json = try await backend.loadSiteContent(key: "faithContent"),
               let data = json.data(using: .utf8),
               let decoded = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                payload = decoded
            } else {
                payload = [
                    "ar": ["title":"اكتشف إيماننا", "intro":"اكتشف أسس الإيمان المسيحي والكتاب المقدس والأسرار والصلاة والقديسين والأزمنة الليتورجية.", "sections":[]],
                    "fr": ["title":"Découvrir notre foi", "intro":"Découvrez les fondements de la foi chrétienne, les Écritures, les sacrements, la prière, les saints et les temps liturgiques.", "sections":[]],
                    "it": ["title":"Scopri la nostra fede", "intro":"Scopri le basi della fede cristiana, la Sacra Scrittura, i sacramenti, la preghiera, i santi e i tempi liturgici.", "sections":[]],
                    "en": ["title":"Discover Our Faith", "intro":"Explore the foundations of Christian faith, Scripture, sacraments, prayer, saints, and liturgical seasons.", "sections":[]]
                ]
            }
            for code in languageCodes where payload[code] == nil {
                payload[code] = ["title":"", "intro":"", "sections":[]]
            }
            loaded = true
        } catch {
            status = error.localizedDescription
        }
    }

    @MainActor
    private func save() async {
        guard backend.isPriest else {
            status = "Only the verified parish priest can manage this content."
            return
        }
        isSaving = true
        defer { isSaving = false }
        do {
            let data = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
            guard let json = String(data: data, encoding: .utf8) else {
                throw ParishBackendError.invalidSiteContent
            }
            try await backend.saveSiteContent(key: "faithContent", json: json)
            status = labels["saved"] ?? "Saved."
        } catch {
            status = error.localizedDescription
        }
    }
}
