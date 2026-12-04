import SwiftUI

struct ParishLifeAdminView: View {
    let language: ParishLanguage
    @EnvironmentObject private var backend: ParishBackend
    @State private var payload: [String: Any] = [:]
    @State private var items: [[String: Any]] = []
    @State private var tab = 0
    @State private var selectedID: String?
    @State private var loading = false
    @State private var saving = false
    @State private var loaded = false
    @State private var status = ""

    private let keys = ["groups", "activities", "galleries", "videos"]
    private var key: String { keys[tab] }
    private var words: [String: String] {
        switch language {
        case .arabic: return ["title":"إدارة حياة الرعية","groups":"المجموعات","activities":"النشاطات","galleries":"معرض الصور","videos":"الفيديوهات","add":"إضافة عنصر","name":"العنوان","description":"الوصف","date":"التاريخ","image":"رابط الصورة","video":"رابط الفيديو","voice":"رابط الملاحظة الصوتية","save":"حفظ التغييرات","delete":"حذف","loading":"جارٍ التحميل…","saved":"تم حفظ المحتوى.","empty":"لا توجد عناصر في هذا القسم.","hint":"أدخل روابط الوسائط المنشورة عبر خدمة الوسائط الحالية."]
        case .french: return ["title":"Gérer la vie paroissiale","groups":"Groupes","activities":"Activités","galleries":"Galeries photos","videos":"Vidéos","add":"Ajouter un élément","name":"Titre","description":"Description","date":"Date","image":"URL de l’image","video":"URL de la vidéo","voice":"URL du message vocal","save":"Enregistrer","delete":"Supprimer","loading":"Chargement…","saved":"Contenu enregistré.","empty":"Aucun élément dans cette rubrique.","hint":"Saisissez les liens des médias déjà téléversés avec le service actuel."]
        case .italian: return ["title":"Gestisci la vita parrocchiale","groups":"Gruppi","activities":"Attività","galleries":"Gallerie fotografiche","videos":"Video","add":"Aggiungi elemento","name":"Titolo","description":"Descrizione","date":"Data","image":"URL immagine","video":"URL video","voice":"URL messaggio vocale","save":"Salva modifiche","delete":"Elimina","loading":"Caricamento…","saved":"Contenuto salvato.","empty":"Nessun elemento in questa sezione.","hint":"Inserisci i collegamenti ai media già caricati con il servizio esistente."]
        case .english: return ["title":"Manage Parish Life","groups":"Groups","activities":"Activities","galleries":"Photo Galleries","videos":"Videos","add":"Add item","name":"Title","description":"Description","date":"Date","image":"Image URL","video":"Video URL","voice":"Voice note URL","save":"Save changes","delete":"Delete","loading":"Loading…","saved":"Parish Life content saved.","empty":"No items in this section.","hint":"Enter media links already uploaded through the existing media service."]
        }
    }

    var body: some View {
        Form {
            Section {
                Picker("", selection: $tab) {
                    ForEach(0..<4, id: \.self) { index in Text(words[keys[index]] ?? keys[index]).tag(index) }
                }.pickerStyle(.segmented)
                Text(words["hint"] ?? "").font(.footnote).foregroundStyle(.secondary)
                Button { addItem() } label: { Label(words["add"] ?? "", systemImage: "plus.circle.fill") }
            }
            if loading { Section { ProgressView(words["loading"] ?? "") } }
            else if items.isEmpty { Section { Text(words["empty"] ?? "").foregroundStyle(.secondary) } }
            else {
                ForEach(items.indices, id: \.self) { index in
                    Section {
                        TextField("\(words["name"] ?? "Title") — AR", text: localizedField(index, parent: "title", language: "ar"))
                        TextField("\(words["name"] ?? "Title") — FR", text: localizedField(index, parent: "title", language: "fr"))
                        TextField("\(words["name"] ?? "Title") — IT", text: localizedField(index, parent: "title", language: "it"))
                        TextField("\(words["name"] ?? "Title") — EN", text: localizedField(index, parent: "title", language: "en"))
                        ForEach(["AR","FR","IT","EN"], id: \.self) { code in
                            VStack(alignment: .leading) {
                                Text("\(words["description"] ?? "Description") — \(code)").font(.caption).foregroundStyle(.secondary)
                                TextEditor(text: localizedField(index, parent: "description", language: code.lowercased())).frame(minHeight: 65)
                            }
                        }
                        if tab == 1 { TextField(words["date"] ?? "Date", text: field(index, "date")) }
                        if tab == 2 {
                            TextField(words["image"] ?? "Image URL", text: field(index, "image"))
                            TextField(words["image"] ?? "Image URL", text: field(index, "image2"))
                            TextField(words["voice"] ?? "Voice URL", text: field(index, "voiceURL"))
                        }
                        if tab == 3 {
                            TextField(words["video"] ?? "Video URL", text: field(index, "videoURL"))
                            TextField(words["voice"] ?? "Voice URL", text: field(index, "voiceURL"))
                        }
                        Button(role: .destructive) {
                            items.remove(at: index)
                            if selectedID == items[safe: index]?["id"] as? String { selectedID = nil }
                        } label: { Label(words["delete"] ?? "Delete", systemImage: "trash") }
                    } header: {
                        Text(localizedValue(items[index], parent: "title", language: language.rawValue) ?? "\(words[key] ?? key) #\(index + 1)")
                    }
                }
            }
            if !status.isEmpty { Section { Text(status).font(.footnote).foregroundStyle(.secondary) } }
            Section {
                Button { Task { await save() } } label: {
                    HStack { Spacer(); if saving { ProgressView() }; Text(words["save"] ?? "Save"); Spacer() }
                }.disabled(!loaded || loading || saving)
            }
        }
        .scrollContentBackground(.hidden)
        .background(ParishPalette.background)
        .navigationTitle(words["title"] ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .onChange(of: tab) { _ in status = "" }
        .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    private func field(_ index: Int, _ key: String) -> Binding<String> {
        Binding(get: { items.indices.contains(index) ? items[index][key] as? String ?? "" : "" },
                set: { value in guard items.indices.contains(index) else { return }; items[index][key] = value; status = "" })
    }


    private func localizedValue(_ item: [String: Any], parent: String, language code: String) -> String? {
        let languageKey = code.lowercased()
        if let values = item[parent] as? [String: Any], let value = values[languageKey] as? String, !value.isEmpty { return value }
        let legacyKey = parent + languageKey.uppercased()
        if let value = item[legacyKey] as? String, !value.isEmpty { return value }
        return nil
    }

    private func localizedField(_ index: Int, parent: String, language code: String) -> Binding<String> {
        Binding(get: {
            guard items.indices.contains(index) else { return "" }
            return localizedValue(items[index], parent: parent, language: code) ?? ""
        }, set: { value in
            guard items.indices.contains(index) else { return }
            var values = items[index][parent] as? [String: Any] ?? [:]
            values[code.lowercased()] = value
            items[index][parent] = values
            status = ""
        })
    }

    private func normalizeTranslations(_ item: inout [String: Any]) {
        for parent in ["title", "description"] {
            var values = item[parent] as? [String: Any] ?? [:]
            for code in ["ar", "fr", "it", "en"] {
                if values[code] == nil, let legacy = item[parent + code.uppercased()] as? String {
                    values[code] = legacy
                }
            }
            item[parent] = values
            for code in ["AR", "FR", "IT", "EN"] { item.removeValue(forKey: parent + code) }
        }
    }

    private func addItem() {
        var item: [String: Any] = ["id":"parish-\(key)-\(UUID().uuidString)",
            "title":["ar":"","fr":"","it":"","en":""],
            "description":["ar":"","fr":"","it":"","en":""]]
        if tab == 2 { item["images"] = [] }
        if tab == 3 { item["video"] = [:] }
        items.append(item)
    }

    @MainActor private func load() async {
        guard backend.isPriest else { status = "Priest access required."; return }
        loading = true
        defer { loading = false }
        do {
            let raw = try await backend.loadSiteContent(key: "parishLife")
            let source: String
            if let raw { source = raw }
            else if let url = Bundle.main.url(forResource: "parish-life", withExtension: "json") { source = try String(contentsOf: url, encoding: .utf8) }
            else { throw ParishBackendError.invalidSiteContent }
            guard let data = source.data(using: .utf8), let decoded = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw ParishBackendError.invalidSiteContent }
            payload = decoded
            items = decoded[key] as? [[String: Any]] ?? []
            for index in items.indices { normalizeTranslations(&items[index]) }
            loaded = true
        } catch { status = error.localizedDescription }
    }

    @MainActor private func save() async {
        guard backend.isPriest else { status = "Priest access required."; return }
        saving = true
        defer { saving = false }
        do {
            // Preserve all unrelated sections and existing media metadata.
            payload[key] = items
            let data = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
            guard let json = String(data: data, encoding: .utf8) else { throw ParishBackendError.invalidSiteContent }
            try await backend.saveSiteContent(key: "parishLife", json: json)
            status = words["saved"] ?? "Saved."
        } catch { status = error.localizedDescription }
    }
}

private extension Collection {
    subscript(safe index: Index) -> Element? { indices.contains(index) ? self[index] : nil }
}
