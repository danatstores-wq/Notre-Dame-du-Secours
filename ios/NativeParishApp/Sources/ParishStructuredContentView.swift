import AVFoundation
import Foundation
import SwiftUI

struct ParishStructuredContentView: View {
    let json: String
    let section: ParishSection
    let language: ParishLanguage
    var initialMassDate: String? = nil
    var initialMassID: String? = nil

    @State private var payload: [String: Any] = [:]
    @State private var selectedDate = Calendar.current.startOfDay(for: Date())
    @State private var displayedMonth = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: Date())) ?? Date()
    @State private var selectedTab = 0
    @State private var selectedMassID: String?
    @StateObject private var reminderStore = ParishLocalReminderStore()
    @EnvironmentObject private var favoritesStore: ParishFavoritesStore
    @State private var reminderAlert = ""
    @State private var showReminderAlert = false

    private let gold = Color(red: 0.90, green: 0.80, blue: 0.60)
    private let card = Color(red: 0.10, green: 0.15, blue: 0.24)

    private var languageCode: String { language.rawValue }
    private var locale: Locale { Locale(identifier: languageCode) }

    var body: some View {
        Group {
            switch section {
            case .massSchedule:
                massSchedule
            case .announcements:
                announcements
            case .parishLife:
                parishLife
            case .discoverFaith:
                discoverFaith
            default:
                emptyState(text: localized("This section is not available yet.", ar: "هذا القسم غير متاح بعد.", fr: "Cette section n’est pas encore disponible.", it: "Questa sezione non è ancora disponibile."))
            }
        }
        .task(id: json) { decodePayload() }
        .onAppear { applyNotificationRoute() }
        .onReceive(NotificationCenter.default.publisher(for: .parishPersonalRemindersCleared)) { _ in reminderStore.clear() }
        .onChange(of: initialMassDate) { _ in applyNotificationRoute() }
        .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
        .alert(localized("Personal reminder", ar: "تذكير شخصي", fr: "Rappel personnel", it: "Promemoria personale"), isPresented: $showReminderAlert) {
            Button(localized("OK", ar: "حسناً", fr: "OK", it: "OK"), role: .cancel) { }
        } message: {
            Text(reminderAlert)
        }
    }

    private var massSchedule: some View {
        VStack(alignment: .leading, spacing: 14) {
            tabPicker(labels: [
                localized("Masses", ar: "القداديس", fr: "Messes", it: "Messe"),
                localized("Activities", ar: "النشاطات", fr: "Activités", it: "Attività")
            ])
            if remindersEnabled && !reminderStore.reminders.isEmpty {
                myRemindersSection
            }
            HStack {
                Button { shiftMonth(-1) } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text(monthTitle).font(.headline).foregroundStyle(.white)
                Spacer()
                Button { shiftMonth(1) } label: { Image(systemName: "chevron.right") }
            }
            .buttonStyle(.plain)
            .tint(gold)
            calendarGrid
            Button {
                selectedDate = Calendar.current.startOfDay(for: Date())
                displayedMonth = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: Date())) ?? Date()
                selectedMassID = nil
            } label: {
                Text(localized("Today", ar: "اليوم", fr: "Aujourd’hui", it: "Oggi"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(gold)
            }
            Text(selectedDate.formatted(date: .complete, time: .omitted))
                .font(.headline)
                .foregroundStyle(gold)
                .frame(maxWidth: .infinity, alignment: language.isRightToLeft ? .trailing : .leading)
            let items = entriesForSelectedDate
            if items.isEmpty {
                emptyState(text: localized("No events are scheduled for this date.", ar: "لا توجد مواعيد لهذا اليوم.", fr: "Aucun événement n’est prévu à cette date.", it: "Nessun evento previsto per questa data."))
            } else {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    scheduleCard(item)
                }
            }
        }
    }

    private var calendarGrid: some View {
        let calendar = Calendar(identifier: .gregorian)
        let first = calendar.date(from: calendar.dateComponents([.year, .month], from: displayedMonth)) ?? displayedMonth
        let weekday = calendar.component(.weekday, from: first)
        let days = calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        let symbols = weekdaySymbols
        return VStack(spacing: 8) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 7) {
                ForEach(Array(symbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                }
                ForEach(0..<(weekday - 1), id: \.self) { _ in
                    Color.clear.frame(height: 38)
                }
                ForEach(1...days, id: \.self) { day in
                    let date = calendar.date(byAdding: .day, value: day - 1, to: first) ?? first
                    let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
                    let hasItems = entries(on: date).isEmpty == false
                    Button { selectedDate = date; selectedMassID = nil } label: {
                        VStack(spacing: 3) {
                            Text("\(day)").font(.subheadline.weight(isSelected ? .bold : .regular))
                            Circle().fill(hasItems ? gold : .clear).frame(width: 4, height: 4)
                        }
                        .foregroundStyle(isSelected ? Color(red: 0.06, green: 0.10, blue: 0.17) : .white)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(isSelected ? gold : card, in: RoundedRectangle(cornerRadius: 9))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var announcements: some View {
        let items = payload["announcements"] as? [[String: Any]] ?? []
        return VStack(alignment: .leading, spacing: 12) {
            if items.isEmpty {
                emptyState(text: localized("No announcements have been published yet.", ar: "لا توجد إعلانات منشورة حالياً.", fr: "Aucune annonce n’a encore été publiée.", it: "Nessun avviso è stato ancora pubblicato."))
            } else {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .top) {
                            Text(announcementTitle(item))
                                .font(.headline)
                                .foregroundStyle(gold)
                            Spacer(minLength: 8)
                            favoriteButton(for: announcementFavorite(item))
                        }
                        Text(announcementBody(item))
                            .font(.body)
                            .lineSpacing(5)
                            .foregroundStyle(.white)
                        if let date = item["date"] as? String, !date.isEmpty {
                            Label(date, systemImage: "calendar")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if let voice = item["voiceNote"] as? [String: Any],
                           let source = voice["url"] as? String,
                           let url = URL(string: source),
                           url.scheme?.lowercased() == "https" {
                            ParishAnnouncementAudioPlayer(url: url, language: language)
                        }
                        documentLinks(item)
                    }
                    .padding(15)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(card, in: RoundedRectangle(cornerRadius: 15))
                }
            }
        }
    }

    private var parishLife: some View {
        let keys = ["groups", "activities", "galleries", "videos"]
        let labels = [
            localized("Groups", ar: "المجموعات", fr: "Groupes", it: "Gruppi"),
            localized("Activities", ar: "النشاطات", fr: "Activités", it: "Attività"),
            localized("Photos", ar: "الصور", fr: "Photos", it: "Foto"),
            localized("Videos", ar: "الفيديوهات", fr: "Vidéos", it: "Video")
        ]
        let key = keys[min(selectedTab, keys.count - 1)]
        let items = payload[key] as? [[String: Any]] ?? []
        return VStack(alignment: .leading, spacing: 12) {
            tabPicker(labels: labels)
            if items.isEmpty {
                emptyState(text: localized("Nothing has been published in this section yet.", ar: "لا يوجد محتوى منشور في هذا القسم حالياً.", fr: "Aucun contenu n’a encore été publié dans cette rubrique.", it: "Nessun contenuto è stato ancora pubblicato in questa sezione."))
            } else {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 9) {
                        HStack(alignment: .top) {
                            Text(itemText(item, keys: ["title", "name"]))
                                .font(.headline)
                                .foregroundStyle(gold)
                            Spacer(minLength: 8)
                            favoriteButton(for: parishLifeFavorite(item, collection: key))
                        }
                        let description = itemText(item, keys: ["description"])
                        if !description.isEmpty {
                            Text(description).foregroundStyle(.white).lineSpacing(4)
                        }
                        if selectedTab != 3 {
                            let images = (item["images"] as? [Any] ?? []).compactMap { imageValue -> String? in
                                if let value = imageValue as? String { return value }
                                if let object = imageValue as? [String: Any] { return object["url"] as? String }
                                return nil
                            }
                            ForEach(Array(images.enumerated()), id: \.offset) { _, source in
                                if let url = URL(string: source), url.scheme?.lowercased() == "https" {
                                    ParishMediaAssetView(url: url, isVideo: false, language: language)
                                }
                            }
                            if let image = item["image"] as? String,
                               let url = URL(string: image), url.scheme?.lowercased() == "https" {
                                ParishMediaAssetView(url: url, isVideo: false, language: language)
                            }
                        }
                        if selectedTab == 3,
                           let video = item["video"] as? [String: Any],
                           let source = video["url"] as? String,
                           let url = URL(string: source), url.scheme?.lowercased() == "https" {
                            ParishMediaAssetView(url: url, isVideo: true, language: language)
                        }
                        let date = (item["date"] as? String) ?? (item["startDate"] as? String) ?? ""
                        if !date.isEmpty { Text(date).font(.caption).foregroundStyle(.secondary) }
                        let voiceSource = (item["voiceNote"] as? [String: Any])?["url"] as? String
                            ?? item["voiceURL"] as? String ?? ""
                        if selectedTab != 3, let voiceURL = URL(string: voiceSource),
                           voiceURL.scheme?.lowercased() == "https" {
                            ParishAnnouncementAudioPlayer(url: voiceURL, language: language)
                        }
                        documentLinks(item)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(card, in: RoundedRectangle(cornerRadius: 15))
                }
            }
        }
    }

    private var discoverFaith: some View {
        let languageContent = payload[languageCode] as? [String: Any]
            ?? payload["en"] as? [String: Any]
            ?? [:]
        let title = languageContent["title"] as? String ?? ""
        let intro = languageContent["intro"] as? String ?? ""
        let sections = languageContent["sections"] as? [[String: Any]] ?? []
        return VStack(alignment: .leading, spacing: 13) {
            if !title.isEmpty {
                Text(title).font(.title3.bold()).foregroundStyle(gold)
            }
            if !intro.isEmpty {
                Text(intro).foregroundStyle(.white).lineSpacing(5)
            }
            ForEach(Array(sections.enumerated()), id: \.offset) { _, item in
                VStack(alignment: .leading, spacing: 8) {
                    Text(item["title"] as? String ?? "").font(.headline).foregroundStyle(gold)
                    Text(item["text"] as? String ?? "").foregroundStyle(.white).lineSpacing(5)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(card, in: RoundedRectangle(cornerRadius: 14))
            }
            if title.isEmpty && intro.isEmpty && sections.isEmpty {
                emptyState(text: localized("No faith articles have been published yet.", ar: "لم تُنشر مقالات في هذا القسم بعد.", fr: "Aucun article n’a encore été publié.", it: "Nessun articolo è stato ancora pubblicato."))
            }
        }
    }

    private var entriesForSelectedDate: [[String: Any]] { entries(on: selectedDate) }

    private func entries(on date: Date) -> [[String: Any]] {
        let key = date.formatted(.iso8601.year().month().day().dateSeparator(.dash))
        let collection = selectedTab == 0 ? "massSchedule" : "activities"
        let base = payload[collection] as? [[String: Any]] ?? []
        let legacy = selectedTab == 0 ? (payload["specialMasses"] as? [[String: Any]] ?? []) : []
        return (base + legacy).filter { item in
            let itemDate = (item["date"] as? String) ?? (item["startDate"] as? String) ?? (item["datetime"] as? String) ?? ""
            return String(itemDate.prefix(10)) == key
        }
    }

    private var monthTitle: String {
        displayedMonth.formatted(.dateTime.month(.wide).year().locale(locale))
    }

    private var weekdaySymbols: [String] {
        let formatter = DateFormatter()
        formatter.locale = locale
        return formatter.shortWeekdaySymbols
    }

    private func shiftMonth(_ amount: Int) {
        if let next = Calendar.current.date(byAdding: .month, value: amount, to: displayedMonth) {
            displayedMonth = next
        }
    }

    private func scheduleCard(_ item: [String: Any]) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            let title = itemText(item, keys: ["title", "label", "name"])
            let time = (item["time"] as? String) ?? (item["startTime"] as? String) ?? ""
            let location = (item["location"] as? String) ?? (item["place"] as? String) ?? ""
            let description = itemText(item, keys: ["description"])
            HStack(alignment: .top) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(gold)
                Spacer(minLength: 8)
                favoriteButton(for: scheduleFavorite(item, title: title, time: time, location: location, description: description))
            }
            if !time.isEmpty { Label(time, systemImage: "clock").foregroundStyle(.white) }
            if !location.isEmpty { Label(location, systemImage: "mappin.and.ellipse").foregroundStyle(.white) }
            if !description.isEmpty { Text(description).foregroundStyle(.secondary).lineSpacing(4) }
            if !time.isEmpty && remindersEnabled {
                reminderMenu(item: item, time: time, location: location)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(card, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(matchesSelectedMass(item) ? gold : .clear, lineWidth: 2))
    }

    private var remindersEnabled: Bool {
        let preferences = UserDefaults.standard.dictionary(forKey: "parish.notificationPreferences") as? [String: Bool] ?? [:]
        return preferences["reminders"] ?? true
    }

    private var selectedDateKey: String {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: selectedDate)
        return String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
    }

    private func reminderBaseID(item: [String: Any], title: String, time: String) -> String {
        let stableID = (item["id"] as? String) ?? (item["massId"] as? String) ?? (item["eventId"] as? String) ?? title
        let raw = "\(selectedTab == 0 ? "mass" : "activity")|\(stableID)|\(selectedDateKey)|\(time)"
        return Data(raw.utf8).base64EncodedString()
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "=", with: "")
    }

    private func scheduleFavorite(_ item: [String: Any], title: String, time: String, location: String, description: String) -> ParishFavoritePrayer {
        let kind = selectedTab == 0 ? "mass" : "activity"
        let stableID = (item["id"] as? String) ?? (item["massId"] as? String) ?? (item["eventId"] as? String) ?? title
        var textByLanguage: [String: String] = [:]
        for code in ["ar", "en", "fr", "it"] {
            let localizedTitle = localizedValues(item, keys: ["title", "label", "name"])[code] ?? title
            let localizedDescription = localizedValues(item, keys: ["description"])[code] ?? description
            let date = selectedDateKey
            let parts = [date, time, location, localizedDescription].filter { !$0.isEmpty }
            textByLanguage[code] = ([localizedTitle] + parts).joined(separator: "\n")
        }
        let category = kind == "mass"
            ? categoryNames("Mass Schedule", ar: "مواعيد القداديس", fr: "Horaires des messes", it: "Orari delle messe")
            : categoryNames("Parish Activities", ar: "نشاطات الرعية", fr: "Activités paroissiales", it: "Attività parrocchiali")
        var titles = localizedValues(item, keys: ["title", "label", "name"])
        if titles.isEmpty, !title.isEmpty { titles[languageCode] = title }
        return ParishFavoritePrayer(
            id: kind + "|" + stableID + "|" + selectedDateKey + "|" + time,
            title: titles,
            text: textByLanguage,
            categoryTitle: category,
            kind: kind
        )
    }

    private func reminderMenu(item: [String: Any], time: String, location: String) -> some View {
        let title = itemText(item, keys: ["title", "label", "name"])
        let baseID = reminderBaseID(item: item, title: title, time: time)
        let existing = reminderStore.reminders.first { $0.id.hasPrefix(baseID + "-") }
        return Menu {
            Button(localized("1 day before", ar: "قبل يوم", fr: "1 jour avant", it: "1 giorno prima")) {
                Task { await createReminder(item: item, title: title, time: time, location: location, leadMinutes: 1440, baseID: baseID) }
            }
            Button(localized("1 hour before", ar: "قبل ساعة", fr: "1 heure avant", it: "1 ora prima")) {
                Task { await createReminder(item: item, title: title, time: time, location: location, leadMinutes: 60, baseID: baseID) }
            }
            Button(localized("At event time", ar: "عند الموعد", fr: "À l’heure de l’événement", it: "All’ora dell’evento")) {
                Task { await createReminder(item: item, title: title, time: time, location: location, leadMinutes: 0, baseID: baseID) }
            }
            if let existing {
                Button(localized("Cancel reminder", ar: "إلغاء التذكير", fr: "Annuler le rappel", it: "Annulla promemoria"), role: .destructive) {
                    Task { await reminderStore.cancel(existing) }
                }
            }
        } label: {
            Label(
                existing == nil
                    ? localized("Remind me", ar: "ذكّرني", fr: "Me rappeler", it: "Ricordamelo")
                    : localized("Reminder set", ar: "تم ضبط التذكير", fr: "Rappel activé", it: "Promemoria impostato"),
                systemImage: existing == nil ? "bell.badge" : "bell.badge.fill"
            )
            .font(.caption.weight(.semibold))
        }
        .tint(gold)
    }

    private func createReminder(
        item: [String: Any],
        title: String,
        time: String,
        location: String,
        leadMinutes: Int,
        baseID: String
    ) async {
        do {
            try await reminderStore.schedule(
                id: baseID,
                title: title,
                location: location,
                section: .massSchedule,
                date: selectedDateKey,
                time: time,
                leadMinutes: leadMinutes,
                language: language
            )
            reminderAlert = localized("Reminder saved on this iPhone.", ar: "تم حفظ التذكير على هذا الهاتف.", fr: "Rappel enregistré sur cet iPhone.", it: "Promemoria salvato su questo iPhone.")
        } catch {
            reminderAlert = error.localizedDescription
        }
        showReminderAlert = true
    }

    private var myRemindersSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(localized("My reminders", ar: "تذكيراتي", fr: "Mes rappels", it: "I miei promemoria"))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(gold)
            ForEach(reminderStore.reminders) { reminder in
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(reminder.title).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                        Text("\(reminder.date) · \(reminder.time) · \(reminder.leadMinutes == 1440 ? localized("1 day before", ar: "قبل يوم", fr: "1 jour avant", it: "1 giorno prima") : reminder.leadMinutes == 60 ? localized("1 hour before", ar: "قبل ساعة", fr: "1 heure avant", it: "1 ora prima") : localized("At event time", ar: "عند الموعد", fr: "À l’heure de l’événement", it: "All’ora dell’evento"))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    Button(localized("Cancel", ar: "إلغاء", fr: "Annuler", it: "Annulla")) {
                        Task { await reminderStore.cancel(reminder) }
                    }
                    .font(.caption.weight(.semibold))
                    .tint(gold)
                }
                .padding(10)
                .background(card.opacity(0.8), in: RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(12)
        .background(card.opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
    }

    private func matchesSelectedMass(_ item: [String: Any]) -> Bool {
        guard let selectedMassID else { return false }
        let itemID = (item["massId"] as? String) ?? (item["id"] as? String)
        return itemID == selectedMassID
    }

    private func applyNotificationRoute() {
        guard section == .massSchedule, let rawDate = initialMassDate else { return }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        let dateText = String(rawDate.prefix(10))
        guard let date = formatter.date(from: dateText) else { return }
        selectedDate = Calendar.current.startOfDay(for: date)
        displayedMonth = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: date)) ?? date
        selectedMassID = initialMassID
        selectedTab = 0
    }

    private func tabPicker(labels: [String]) -> some View {
        HStack(spacing: 7) {
            ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                Button(label) { selectedTab = index }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(selectedTab == index ? Color(red: 0.06, green: 0.10, blue: 0.17) : .white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 9)
                    .background(selectedTab == index ? gold : card, in: Capsule())
            }
        }
    }

    private func favoriteButton(for favorite: ParishFavoritePrayer) -> some View {
        let isSaved = favoritesStore.contains(favorite.id)
        return Button { favoritesStore.toggle(favorite) } label: {
            Image(systemName: isSaved ? "star.fill" : "star")
                .font(.body.weight(.semibold))
                .foregroundStyle(gold)
                .padding(.horizontal, 4)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(localized(isSaved ? "Remove from favorites" : "Add to favorites",
            ar: isSaved ? "إزالة من المفضلة" : "إضافة إلى المفضلة",
            fr: isSaved ? "Retirer des favoris" : "Ajouter aux favoris",
            it: isSaved ? "Rimuovi dai preferiti" : "Aggiungi ai preferiti"))
    }

    private func announcementFavorite(_ item: [String: Any]) -> ParishFavoritePrayer {
        var titles = localizedValues(item, keys: ["title"])
        if titles.isEmpty {
            let displayedTitle = announcementTitle(item)
            if !displayedTitle.isEmpty { titles[languageCode] = displayedTitle }
        }
        var bodies = localizedValues(item, keys: ["body"])
        if bodies.isEmpty {
            let displayedBody = announcementBody(item)
            if !displayedBody.isEmpty { bodies[languageCode] = displayedBody }
        }
        if bodies.values.allSatisfy({ $0.isEmpty }), let date = item["date"] as? String, !date.isEmpty {
            bodies = ["ar": date, "en": date, "fr": date, "it": date]
        }
        let stableID = (item["id"] as? String) ?? (item["announcementId"] as? String)
            ?? ((item["date"] as? String ?? "") + "|" + titles.keys.sorted().map { titles[$0] ?? "" }.joined(separator: "|"))
        return ParishFavoritePrayer(id: "announcement|" + stableID, title: titles, text: bodies,
            categoryTitle: categoryNames("Announcements", ar: "الإعلانات", fr: "Annonces", it: "Avvisi"), kind: "announcement")
    }

    private func parishLifeFavorite(_ item: [String: Any], collection: String) -> ParishFavoritePrayer {
        var titles = localizedValues(item, keys: ["title", "name"])
        if titles.isEmpty {
            let displayedTitle = itemText(item, keys: ["title", "name"])
            if !displayedTitle.isEmpty { titles[languageCode] = displayedTitle }
        }
        var descriptions = localizedValues(item, keys: ["description"])
        if descriptions.isEmpty {
            let displayedDescription = itemText(item, keys: ["description"])
            if !displayedDescription.isEmpty { descriptions[languageCode] = displayedDescription }
        }
        if descriptions.values.allSatisfy({ $0.isEmpty }) {
            let date = (item["date"] as? String) ?? (item["startDate"] as? String) ?? ""
            if !date.isEmpty { descriptions = ["ar": date, "en": date, "fr": date, "it": date] }
        }
        let stableID = (item["id"] as? String) ?? (item["eventId"] as? String) ?? (item["activityId"] as? String)
            ?? (((item["date"] as? String) ?? (item["startDate"] as? String) ?? "") + "|" + titles.keys.sorted().map { titles[$0] ?? "" }.joined(separator: "|"))
        let category: [String: String]
        switch collection {
        case "groups": category = categoryNames("Groups", ar: "المجموعات", fr: "Groupes", it: "Gruppi")
        case "activities": category = categoryNames("Activities", ar: "النشاطات", fr: "Activités", it: "Attività")
        case "galleries": category = categoryNames("Photos", ar: "الصور", fr: "Photos", it: "Foto")
        default: category = categoryNames("Videos", ar: "الفيديوهات", fr: "Vidéos", it: "Video")
        }
        return ParishFavoritePrayer(id: "parishLife|" + collection + "|" + stableID, title: titles, text: descriptions,
            categoryTitle: category, kind: "parishLife")
    }

    private func localizedValues(_ item: [String: Any], keys: [String]) -> [String: String] {
        var result: [String: String] = [:]
        for code in ["ar", "en", "fr", "it"] {
            for key in keys {
                if let value = item[key + code.uppercased()] as? String, !value.isEmpty { result[code] = value; break }
                if let values = item[key] as? [String: Any], let value = values[code] as? String, !value.isEmpty { result[code] = value; break }
                if let value = item[key] as? String, !value.isEmpty { result[code] = value; break }
            }
        }
        return result
    }

    private func categoryNames(_ en: String, ar: String, fr: String, it: String) -> [String: String] {
        ["en": en, "ar": ar, "fr": fr, "it": it]
    }
    private func itemText(_ item: [String: Any], keys: [String]) -> String {
        for key in keys {
            let upper = languageCode.uppercased()
            if let value = item[key + upper] as? String, !value.isEmpty { return value }
            if let map = item[key] as? [String: Any],
               let value = map[languageCode] as? String, !value.isEmpty { return value }
            if let value = item[key] as? String, !value.isEmpty { return value }
        }
        return ""
    }

    private func announcementTitle(_ item: [String: Any]) -> String {
        item["title" + languageCode.uppercased()] as? String
            ?? ((item["title"] as? [String: Any])?[languageCode] as? String)
            ?? item["title"] as? String
            ?? ""
    }

    private func announcementBody(_ item: [String: Any]) -> String {
        item["body" + languageCode.uppercased()] as? String
            ?? ((item["body"] as? [String: Any])?[languageCode] as? String)
            ?? item["body"] as? String
            ?? ""
    }

    private func decodePayload() {
        guard let data = json.data(using: .utf8),
              let value = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            payload = [:]
            return
        }
        payload = value
    }

    @ViewBuilder
    private func documentLinks(_ item: [String: Any]) -> some View {
        let documents = item["documents"] as? [[String: Any]] ?? []
        if !documents.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(localized("PDF documents", ar: "ملفات PDF", fr: "Documents PDF", it: "Documenti PDF"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(gold)
                ForEach(Array(documents.enumerated()), id: \.offset) { entry in
                    if let source = entry.element["url"] as? String,
                       let url = URL(string: source),
                       url.scheme?.lowercased() == "https" {
                        Link(destination: url) {
                            Label(entry.element["name"] as? String ?? "PDF", systemImage: "doc.text")
                                .font(.footnote)
                                .foregroundStyle(gold)
                        }
                    }
                }
            }
        }
    }

    private func emptyState(text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(20)
            .background(card, in: RoundedRectangle(cornerRadius: 14))
    }

    private func localized(_ en: String, ar: String, fr: String, it: String) -> String {
        switch language {
        case .arabic: return ar
        case .french: return fr
        case .italian: return it
        case .english: return en
        }
    }
}


private struct ParishAnnouncementAudioPlayer: View {
    let url: URL
    let language: ParishLanguage

    @State private var player: AVPlayer?
    @State private var isPlaying = false
    @State private var duration: Double = 0

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Button(action: togglePlayback) {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.headline)
                        .foregroundStyle(Color(red: 0.06, green: 0.10, blue: 0.17))
                        .frame(width: 38, height: 38)
                        .background(Color(red: 0.90, green: 0.80, blue: 0.60), in: Circle())
                }
                .buttonStyle(.plain)
                Text(localized("Voice message", ar: "رسالة صوتية", fr: "Message vocal", it: "Messaggio vocale"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer(minLength: 4)
                Image(systemName: "waveform")
                    .foregroundStyle(.secondary)
            }

            TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                VStack(spacing: 3) {
                    Slider(
                        value: Binding(
                            get: { min(max(currentTime, 0), max(duration, 1)) },
                            set: { seek(to: $0) }
                        ),
                        in: 0...max(duration, 1)
                    )
                    .tint(Color(red: 0.90, green: 0.80, blue: 0.60))
                    HStack {
                        Text(timeLabel(currentTime))
                        Spacer()
                        Text(timeLabel(duration))
                    }
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)) { notification in
            guard let finishedItem = notification.object as? AVPlayerItem,
                  finishedItem === player?.currentItem else { return }
            isPlaying = false
            player?.seek(to: .zero)
        }
        .onDisappear {
            player?.pause()
            isPlaying = false
        }
    }

    private var currentTime: Double {
        guard let player else { return 0 }
        let seconds = player.currentTime().seconds
        return seconds.isFinite ? max(seconds, 0) : 0
    }

    private func togglePlayback() {
        if player == nil {
            let item = AVPlayerItem(url: url)
            player = AVPlayer(playerItem: item)
            Task {
                do {
                    let asset = AVURLAsset(url: url)
                    let loadedDuration = try await asset.load(.duration)
                    let seconds = loadedDuration.seconds
                    if seconds.isFinite { duration = max(seconds, 0) }
                } catch {
                    duration = 0
                }
            }
        }

        guard let player else { return }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            if duration > 0, currentTime >= duration {
                player.seek(to: .zero)
            }
            player.play()
            isPlaying = true
        }
    }

    private func seek(to seconds: Double) {
        guard let player, seconds.isFinite else { return }
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
    }

    private func timeLabel(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    private func localized(_ en: String, ar: String, fr: String, it: String) -> String {
        switch language {
        case .arabic: return ar
        case .french: return fr
        case .italian: return it
        case .english: return en
        }
    }
}
