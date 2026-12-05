import SwiftUI

private enum SaintsCalendarPalette {
    static let background = Color(red: 16/255, green: 26/255, blue: 49/255)
    static let card = Color(red: 25/255, green: 39/255, blue: 66/255)
    static let gold = Color(red: 200/255, green: 169/255, blue: 106/255)
    static let muted = Color(red: 190/255, green: 197/255, blue: 210/255)
}

private struct SaintsCalendarPayload: Decodable {
    let year: Int
    let catholic: [String: [CatholicSaintEntry]]
    let maronite: [String: [String: MaroniteSaintValue]]
}

private struct CatholicSaintEntry: Decodable {
    let month: Int
    let day: Int
    let name: String
    let rank: String?
}

private enum MaroniteSaintValue: Decodable {
    case one(String)
    case many([String])

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let names = try? container.decode([String].self) {
            self = .many(names)
        } else {
            self = .one(try container.decode(String.self))
        }
    }

    var names: [String] {
        switch self {
        case .one(let name): return [name]
        case .many(let names): return names
        }
    }
}

struct ParishSaintsCalendarView: View {
    let language: ParishLanguage

    @State private var selectedDate = Date()
    @State private var visibleMonth = Calendar(identifier: .gregorian).dateInterval(of: .month, for: Date())?.start ?? Date()
    @State private var loadedPayload: SaintsCalendarPayload?
    @State private var loadedYear: Int?
    @State private var isLoadingYear = false
    @State private var loadFailed = false
    @State private var liveMaroniteEntries: [String] = []
    @State private var liveMaroniteKey = ""

    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.locale = Locale(identifier: language.rawValue)
        // Keep the parish calendar Monday-first in every app language.
        value.firstWeekday = 2
        return value
    }

    private var locale: Locale { Locale(identifier: language.rawValue) }

    private var payload: SaintsCalendarPayload? { loadedYear == calendar.component(.year, from: visibleMonth) ? loadedPayload : nil }

    private var daysInMonth: Int {
        calendar.range(of: .day, in: .month, for: visibleMonth)?.count ?? 30
    }

    private var leadingEmptyDays: Int {
        let weekday = calendar.component(.weekday, from: visibleMonth)
        return (weekday - calendar.firstWeekday + 7) % 7
    }

    private var selectedKey: String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: selectedDate)
    }

    private var selectedCatholicEntries: [String] {
        guard let payload else { return [] }
        let entries = payload.catholic[language.rawValue] ?? payload.catholic["en"] ?? []
        let month = calendar.component(.month, from: selectedDate)
        let day = calendar.component(.day, from: selectedDate)
        return entries.filter { $0.month == month && $0.day == day }.map(\.name)
    }

    private var selectedMaroniteEntries: [String] {
        guard let payload else { return liveMaroniteKey == selectedKey ? liveMaroniteEntries : [] }
        let key = language == .arabic ? "ar" : "en"
        let bundled = payload.maronite[key]?[selectedKey]?.names ?? []
        return bundled.isEmpty && liveMaroniteKey == selectedKey ? liveMaroniteEntries : bundled
    }

    private var monthTitle: String {
        visibleMonth.formatted(Date.FormatStyle(date: .omitted, time: .omitted).month(.wide).year().locale(locale))
    }

    private var weekdaySymbols: [String] {
        let formatter = DateFormatter()
        formatter.locale = locale
        let symbols = formatter.veryShortStandaloneWeekdaySymbols ?? formatter.veryShortWeekdaySymbols ?? []
        guard symbols.count == 7 else { return symbols }
        let start = max(0, min(6, calendar.firstWeekday - 1))
        return Array(symbols[start...]) + Array(symbols[..<start])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            monthNavigation
            calendarGrid
            Text(selectedDate.formatted(date: .complete, time: .omitted))
                .font(.headline)
                .foregroundStyle(SaintsCalendarPalette.gold)

            if let payload, payload.year == calendar.component(.year, from: visibleMonth) {
                traditionSection(
                    title: language == .arabic ? "الروزنامة الكاثوليكية" :
                        language == .french ? "Calendrier catholique" :
                        language == .italian ? "Calendario cattolico" : "Catholic Calendar",
                    names: selectedCatholicEntries,
                    unavailable: language == .arabic
                        ? "لا تتوفر أسماء كاثوليكية باللغة العربية في البيانات الحالية."
                        : (language == .french ? "Aucune célébration indiquée pour cette date." :
                           language == .italian ? "Nessuna celebrazione indicata per questa data." :
                           "No Catholic celebration is listed for this date.")
                )
                traditionSection(
                    title: language == .arabic ? "الروزنامة المارونية" :
                        language == .french ? "Calendrier maronite" :
                        language == .italian ? "Calendario maronita" : "Maronite Calendar",
                    names: selectedMaroniteEntries,
                    unavailable: language == .arabic ? "لا توجد أعياد مارونية مدرجة لهذا اليوم." :
                        language == .french ? "Aucune fête maronite indiquée pour cette date." :
                        language == .italian ? "Nessuna festa maronita indicata per questa data." :
                        "No Maronite feast is listed for this date."
                )
            } else {
                Text(calendarStatusMessage)
                    .font(.footnote)
                    .foregroundStyle(SaintsCalendarPalette.muted)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(SaintsCalendarPalette.card, in: RoundedRectangle(cornerRadius: 14))
            }
        }
        .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
        .task(id: calendar.component(.year, from: visibleMonth)) {
            await loadCalendarYear(calendar.component(.year, from: visibleMonth))
        }
        .task(id: selectedKey) { await loadMaroniteForSelectedDate() }
    }

    private var calendarStatusMessage: String {
        if isLoadingYear {
            return language == .arabic ? "جارٍ تحميل بيانات التقويم…" :
                language == .french ? "Chargement des données du calendrier…" :
                language == .italian ? "Caricamento dei dati del calendario…" : "Loading calendar data…"
        }
        if loadFailed {
            return language == .arabic ? "تعذّر تحميل بيانات هذه السنة. تحقق من الاتصال وحاول مجددًا." :
                language == .french ? "Impossible de charger cette année. Vérifiez votre connexion et réessayez." :
                language == .italian ? "Impossibile caricare quest’anno. Controlla la connessione e riprova." :
                "Calendar data for this year could not be loaded. Check your connection and try again."
        }
        return language == .arabic ? "لا تتوفر بيانات لهذه السنة حاليًا." :
            language == .french ? "Aucune donnée n’est encore disponible pour cette année." :
            language == .italian ? "I dati per quest’anno non sono ancora disponibili." :
            "Calendar data for this year is not available yet."
    }

    @MainActor
    private func loadCalendarYear(_ year: Int) async {
        if loadedYear == year, loadedPayload != nil { return }
        isLoadingYear = true
        loadFailed = false
        defer { isLoadingYear = false }

        if let bundledURL = Bundle.main.url(forResource: String(year), withExtension: "json"),
           let data = try? Data(contentsOf: bundledURL),
           let bundled = try? JSONDecoder().decode(SaintsCalendarPayload.self, from: data),
           bundled.year == year {
            loadedPayload = bundled
            loadedYear = year
            return
        }

        guard let url = URL(string: "https://raw.githubusercontent.com/danatstores-wq/Notre-Dame-du-Secours/main/src/data/saints-calendar/\(year).json") else {
            loadFailed = true
            return
        }
        do {
            var request = URLRequest(url: url)
            request.cachePolicy = .returnCacheDataElseLoad
            request.timeoutInterval = 20
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw URLError(.badServerResponse)
            }
            // A missing year file means the parish has not published that year's calendar yet,
            // not that the user's internet connection failed.
            if http.statusCode == 404 {
                await loadExternalCalendarFallback(year)
                return
            }
            guard (200..<300).contains(http.statusCode) else {
                throw URLError(.badServerResponse)
            }
            let decoded = try JSONDecoder().decode(SaintsCalendarPayload.self, from: data)
            guard decoded.year == year else { throw URLError(.cannotDecodeContentData) }
            loadedPayload = decoded
            loadedYear = year
        } catch {
            await loadExternalCalendarFallback(year)
        }
    }

: some View {
        HStack {
            Button {
                changeMonth(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .foregroundStyle(SaintsCalendarPalette.gold)
                    .frame(width: 40, height: 40)
                    .background(SaintsCalendarPalette.card, in: Circle())
            }
            .accessibilityLabel(language == .arabic ? "الشهر السابق" : language == .french ? "Mois précédent" : language == .italian ? "Mese precedente" : "Previous month")

            Spacer()
            Text(monthTitle)
                .font(.headline)
                .foregroundStyle(.white)
            Spacer()

            Button {
                changeMonth(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .foregroundStyle(SaintsCalendarPalette.gold)
                    .frame(width: 40, height: 40)
                    .background(SaintsCalendarPalette.card, in: Circle())
            }
            .accessibilityLabel(language == .arabic ? "الشهر التالي" : language == .french ? "Mois suivant" : language == .italian ? "Mese successivo" : "Next month")
        }
    }

    private var calendarGrid: some View {
        VStack(spacing: 8) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 8) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(SaintsCalendarPalette.gold)
                        .frame(maxWidth: .infinity)
                }
                ForEach(0..<leadingEmptyDays, id: \.self) { _ in
                    Color.clear.frame(height: 38)
                }
                ForEach(1...daysInMonth, id: \.self) { day in
                    if let date = calendar.date(byAdding: .day, value: day - 1, to: visibleMonth) {
                        Button {
                            selectedDate = date
                        } label: {
                            Text("\(day)")
                                .font(.subheadline.weight(calendar.isDate(date, inSameDayAs: selectedDate) ? .bold : .regular))
                                .foregroundStyle(calendar.isDate(date, inSameDayAs: selectedDate) ? SaintsCalendarPalette.background : .white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 38)
                                .background(
                                    calendar.isDate(date, inSameDayAs: selectedDate) ? SaintsCalendarPalette.gold : SaintsCalendarPalette.card,
                                    in: RoundedRectangle(cornerRadius: 9)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(12)
        .background(SaintsCalendarPalette.card.opacity(0.55), in: RoundedRectangle(cornerRadius: 16))
    }

    private func traditionSection(title: String, names: [String], unavailable: String) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(SaintsCalendarPalette.gold)
            if names.isEmpty {
                Text(unavailable)
                    .font(.footnote)
                    .foregroundStyle(SaintsCalendarPalette.muted)
            } else {
                ForEach(Array(names.enumerated()), id: \.offset) { _, name in
                    Text(name)
                        .font(.body)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SaintsCalendarPalette.card, in: RoundedRectangle(cornerRadius: 14))
    }

    private func changeMonth(by offset: Int) {
        guard let next = calendar.date(byAdding: .month, value: offset, to: visibleMonth) else { return }
        visibleMonth = next
        selectedDate = next
    }
}
