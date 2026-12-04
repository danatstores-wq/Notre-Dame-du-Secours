import SwiftUI

struct ParishPriestControlBoardView: View {
    let language: ParishLanguage
    @EnvironmentObject private var backend: ParishBackend
    @EnvironmentObject private var appState: ParishAppState
    @Environment(\.dismiss) private var dismiss

    private var labels: (String, String, String, String) {
        switch language {
        case .arabic: return ("لوحة تحكم الكاهن", "مواعيد القداديس", "طلبات الصلاة", "قريباً")
        case .french: return ("Tableau du curé", "Horaires des messes", "Intentions de prière", "Bientôt")
        case .italian: return ("Pannello del parroco", "Orari delle Messe", "Intenzioni di preghiera", "Presto")
        case .english: return ("Priest Control Board", "Mass Schedule", "Prayer Requests", "Coming soon")
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        ParishMassScheduleAdminView(language: language)
                            .environmentObject(backend)
                    } label: {
                        Label(labels.1, systemImage: "calendar")
                    }
                    NavigationLink {
                        ParishAnnouncementsAdminView(language: language)
                            .environmentObject(backend)
                    } label: {
                        Label(language == .arabic ? "إعلانات الكاهن" : language == .french ? "Annonces du curé" : language == .italian ? "Avvisi del parroco" : "Priest Announcements", systemImage: "megaphone.fill")
                    }
                    NavigationLink {
                        ParishPrayerLibraryAdminView(language: language)
                            .environmentObject(backend)
                    } label: {
                        Label(language == .arabic ? "مكتبة الصلوات" : language == .french ? "Bibliothèque de prières" : language == .italian ? "Biblioteca delle preghiere" : "Prayer Library", systemImage: "hands.sparkles")
                    }
                    Button {
                        dismiss()
                        appState.select(.prayerRequests)
                    } label: {
                        Label(labels.2, systemImage: "hands.sparkles")
                    }
                }
                Section(language == .arabic ? "إدارة المحتوى" : language == .french ? "Gestion du contenu" : language == .italian ? "Gestione contenuti" : "Content management") {
                    NavigationLink {
                        ParishLifeAdminView(language: language)
                            .environmentObject(backend)
                    } label: {
                        Label(language == .arabic ? "حياة الرعية" : language == .french ? "Vie paroissiale" : language == .italian ? "Vita parrocchiale" : "Parish Life", systemImage: "person.3.fill")
                    }
                    NavigationLink {
                        ParishFaithContentAdminView(language: language)
                            .environmentObject(backend)
                    } label: {
                        Label(language == .arabic ? "اكتشف إيماننا" : language == .french ? "Découvrir notre foi" : language == .italian ? "Scopri la nostra fede" : "Discover Our Faith", systemImage: "book.closed.fill")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(ParishPalette.background)
            .navigationTitle(labels.0)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(language == .arabic ? "إغلاق" : language == .french ? "Fermer" : language == .italian ? "Chiudi" : "Close") { dismiss() }
                }
            }
        }
        .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
    }
}

struct ParishMassScheduleAdminView: View {
    let language: ParishLanguage
    @EnvironmentObject private var backend: ParishBackend
    @Environment(\.dismiss) private var dismiss
    @State private var payload: [String: Any] = [:]
    @State private var entries: [[String: Any]] = []
    @State private var selectedDate = Date()
    @State private var selectedID: String?
    @State private var time = "09:00"
    @State private var location = ""
    @State private var titleAR = ""
    @State private var titleFR = ""
    @State private var titleIT = ""
    @State private var titleEN = ""
    @State private var descriptionAR = ""
    @State private var descriptionFR = ""
    @State private var descriptionIT = ""
    @State private var descriptionEN = ""
    @State private var isLoading = false
    @State private var isSaving = false
    @State private var status = ""
    @State private var loaded = false

    private var words: [String: String] {
        switch language {
        case .arabic:
            return ["title":"إدارة مواعيد القداديس","hint":"اختر التاريخ وأضف القداس. الموعد خاص بهذا التاريخ ويمكن نسخه إلى كل الأيام المماثلة من الأسبوع في الشهر نفسه.","date":"التاريخ المحدد","add":"إضافة قداس لهذا اليوم","time":"الوقت","location":"المكان","ar":"العربية","fr":"الفرنسية","it":"الإيطالية","en":"الإنجليزية","massTitle":"عنوان القداس","description":"الوصف","copy":"نسخ إلى الأيام المماثلة في هذا الشهر","remove":"حذف","save":"حفظ التغييرات","loading":"جارٍ تحميل المواعيد…","saved":"تم حفظ مواعيد القداديس.","empty":"لا يوجد قداس في هذا التاريخ.","error":"تعذّر تحميل المواعيد." ]
        case .french:
            return ["title":"Gérer les horaires des messes","hint":"Choisissez une date et ajoutez une messe. Elle concerne cette date uniquement et peut être copiée aux mêmes jours de la semaine du mois.","date":"Date sélectionnée","add":"Ajouter une messe à cette date","time":"Heure","location":"Lieu","ar":"Arabe","fr":"Français","it":"Italien","en":"Anglais","massTitle":"Titre de la messe","description":"Description","copy":"Copier aux mêmes jours de ce mois","remove":"Supprimer","save":"Enregistrer","loading":"Chargement des horaires…","saved":"Les horaires ont été enregistrés.","empty":"Aucune messe à cette date.","error":"Impossible de charger les horaires."]
        case .italian:
            return ["title":"Gestisci gli orari delle Messe","hint":"Scegli una data e aggiungi una Messa. Vale solo per quella data e può essere copiata negli stessi giorni della settimana del mese.","date":"Data selezionata","add":"Aggiungi una Messa per questa data","time":"Ora","location":"Luogo","ar":"Arabo","fr":"Francese","it":"Italiano","en":"Inglese","massTitle":"Titolo della Messa","description":"Descrizione","copy":"Copia negli stessi giorni di questo mese","remove":"Elimina","save":"Salva modifiche","loading":"Caricamento degli orari…","saved":"Orari delle Messe salvati.","empty":"Nessuna Messa in questa data.","error":"Impossibile caricare gli orari."]
        case .english:
            return ["title":"Manage Mass Times","hint":"Choose a date and add a Mass. It applies to that date only and can be copied to every matching weekday in the same month.","date":"Selected date","add":"Add Mass for this date","time":"Time","location":"Location","ar":"Arabic","fr":"French","it":"Italian","en":"English","massTitle":"Mass title","description":"Description","copy":"Copy to matching weekdays this month","remove":"Delete","save":"Save changes","loading":"Loading Mass times…","saved":"Mass times saved.","empty":"No Mass is scheduled for this date.","error":"Could not load Mass times."]
        }
    }

    private var dateKey: String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: selectedDate)
    }

    private var selectedIndexes: [Int] {
        entries.indices.filter { (($0 < entries.count ? entries[$0]["date"] as? String : nil) ?? "").prefix(10) == dateKey }
    }

    var body: some View {
        Form {
            Section {
                Text(words["hint"] ?? "")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                DatePicker(words["date"] ?? "", selection: $selectedDate, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                Button {
                    addMass()
                } label: {
                    Label(words["add"] ?? "", systemImage: "plus.circle.fill")
                }
            }
            if isLoading {
                Section { ProgressView(words["loading"] ?? "").tint(ParishPalette.gold) }
            } else if selectedIndexes.isEmpty {
                Section { Text(words["empty"] ?? "").foregroundStyle(.secondary) }
            } else {
                ForEach(selectedIndexes, id: \.self) { index in
                    Section {
                        if selectedID != entries[index]["id"] as? String {
                            Button {
                                selectEntry(index)
                            } label: {
                                HStack {
                                    Text((entries[index]["title" + language.rawValue.uppercased()] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? (entries[index]["time"] as? String ?? "Mass"))
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.caption)
                                }
                            }
                        } else {
                            editorFields
                            Button {
                                copySelectedToMatchingWeekdays()
                            } label: {
                                Label(words["copy"] ?? "", systemImage: "calendar.badge.plus")
                                    .font(.subheadline)
                            }
                            Button(role: .destructive) {
                                entries.remove(at: index)
                                selectedID = nil
                                clearFields()
                            } label: {
                                Label(words["remove"] ?? "", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            if !status.isEmpty {
                Section { Text(status).font(.footnote).foregroundStyle(status == words["saved"] ? .green : .orange) }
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
        .onChange(of: selectedDate) { _ in
            selectedID = nil
            clearFields()
            if let first = selectedIndexes.first { selectEntry(first) }
        }
    }

    @ViewBuilder
    private var editorFields: some View {
        TextField(words["time"] ?? "", text: $time)
            .textInputAutocapitalization(.never)
        TextField(words["location"] ?? "", text: $location)
        languageFields(code: "ar", title: $titleAR, description: $descriptionAR)
        languageFields(code: "fr", title: $titleFR, description: $descriptionFR)
        languageFields(code: "it", title: $titleIT, description: $descriptionIT)
        languageFields(code: "en", title: $titleEN, description: $descriptionEN)
    }

    private func languageFields(code: String, title: Binding<String>, description: Binding<String>) -> some View {
        Group {
            TextField("\(words["massTitle"] ?? "") — \(words[code] ?? code)", text: title)
            VStack(alignment: .leading) {
                Text("\(words["description"] ?? "") — \(words[code] ?? code)")
                    .font(.caption).foregroundStyle(.secondary)
                TextEditor(text: description)
                    .frame(minHeight: 75)
            }
        }
    }

    @MainActor
    private func load() async {
        guard backend.isPriest else { status = "Priest access required."; return }
        isLoading = true
        defer { isLoading = false }
        do {
            var raw = try await backend.loadSiteContent(key: "massSchedule")
            if raw == nil, let url = Bundle.main.url(forResource: "mass-schedule", withExtension: "json") {
                raw = try String(contentsOf: url, encoding: .utf8)
            }
            guard let raw, let data = raw.data(using: .utf8),
                  var decoded = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw ParishBackendError.invalidSiteContent
            }
            if let legacy = decoded["specialMasses"] as? [[String: Any]], !legacy.isEmpty {
                var current = decoded["massSchedule"] as? [[String: Any]] ?? []
                for (offset, item) in legacy.enumerated() {
                    var converted = item
                    converted["id"] = item["id"] as? String ?? "legacy-special-\(offset)-\(UUID().uuidString)"
                    converted["date"] = item["date"] as? String ?? item["startDate"] as? String ?? item["datetime"] as? String ?? dateKey
                    current.append(converted)
                }
                decoded["massSchedule"] = current
                decoded.removeValue(forKey: "specialMasses")
            }
            payload = decoded
            entries = decoded["massSchedule"] as? [[String: Any]] ?? []
            loaded = true
            if let first = selectedIndexes.first { selectEntry(first) }
        } catch {
            status = error.localizedDescription
        }
    }

    private func addMass() {
        var item: [String: Any] = [
            "id": "mass-\(UUID().uuidString)",
            "date": dateKey,
            "time": "09:00",
            "titleAR": "قداس", "titleFR": "Messe", "titleIT": "Messa", "titleEN": "Mass",
            "location": ""
        ]
        entries.append(item)
        if let index = entries.indices.last { selectEntry(index) }
        status = ""
    }

    private func selectEntry(_ index: Int) {
        guard entries.indices.contains(index) else { return }
        let item = entries[index]
        selectedID = item["id"] as? String
        time = item["time"] as? String ?? ""
        location = item["location"] as? String ?? ""
        titleAR = item["titleAR"] as? String ?? ""
        titleFR = item["titleFR"] as? String ?? ""
        titleIT = item["titleIT"] as? String ?? ""
        titleEN = item["titleEN"] as? String ?? ""
        descriptionAR = item["descriptionAR"] as? String ?? ""
        descriptionFR = item["descriptionFR"] as? String ?? ""
        descriptionIT = item["descriptionIT"] as? String ?? ""
        descriptionEN = item["descriptionEN"] as? String ?? ""
    }

    private func clearFields() {
        time = "09:00"; location = ""
        titleAR = ""; titleFR = ""; titleIT = ""; titleEN = ""
        descriptionAR = ""; descriptionFR = ""; descriptionIT = ""; descriptionEN = ""
    }

    private func applyFieldsToSelected() {
        guard let id = selectedID, let index = entries.firstIndex(where: { ($0["id"] as? String) == id }) else { return }
        entries[index]["time"] = time
        entries[index]["location"] = location
        entries[index]["titleAR"] = titleAR
        entries[index]["titleFR"] = titleFR
        entries[index]["titleIT"] = titleIT
        entries[index]["titleEN"] = titleEN
        entries[index]["descriptionAR"] = descriptionAR
        entries[index]["descriptionFR"] = descriptionFR
        entries[index]["descriptionIT"] = descriptionIT
        entries[index]["descriptionEN"] = descriptionEN
    }

    private func copySelectedToMatchingWeekdays() {
        applyFieldsToSelected()
        guard let id = selectedID,
              let sourceIndex = entries.firstIndex(where: { ($0["id"] as? String) == id }) else { return }
        let source = entries[sourceIndex]
        let calendar = Calendar(identifier: .gregorian)
        let weekday = calendar.component(.weekday, from: selectedDate)
        let year = calendar.component(.year, from: selectedDate)
        let month = calendar.component(.month, from: selectedDate)
        let dayRange = calendar.range(of: .day, in: .month, for: selectedDate) ?? 1..<2
        let seriesID = source["seriesId"] as? String ?? "mass-series-\(UUID().uuidString)"
        entries[sourceIndex]["seriesId"] = seriesID
        for day in dayRange {
            var components = DateComponents()
            components.year = year; components.month = month; components.day = day
            guard let date = calendar.date(from: components),
                  calendar.component(.weekday, from: date) == weekday else { continue }
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = .current
            formatter.dateFormat = "yyyy-MM-dd"
            let key = formatter.string(from: date)
            if let existing = entries.firstIndex(where: {
                ($0["seriesId"] as? String) == seriesID && (($0["date"] as? String) ?? "").prefix(10) == key
            }) {
                var replacement = source
                replacement["id"] = entries[existing]["id"]
                replacement["date"] = key
                replacement["seriesId"] = seriesID
                entries[existing] = replacement
            } else if key != dateKey {
                var copy = source
                copy["id"] = "mass-\(UUID().uuidString)"
                copy["date"] = key
                copy["seriesId"] = seriesID
                entries.append(copy)
            }
        }
        status = ""
    }

    @MainActor
    private func save() async {
        applyFieldsToSelected()
        isSaving = true
        defer { isSaving = false }
        do {
            payload["massSchedule"] = entries
            let data = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
            guard let json = String(data: data, encoding: .utf8) else { throw ParishBackendError.invalidSiteContent }
            let notificationResult = try await backend.saveSiteContent(key: "massSchedule", json: json)
            status = notificationResult.message(savedMessage: words["saved"] ?? "Saved.", language: language)
        } catch {
            status = error.localizedDescription
        }
    }
}
