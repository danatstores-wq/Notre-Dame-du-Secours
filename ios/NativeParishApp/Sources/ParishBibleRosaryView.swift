import SwiftUI
import Foundation

private enum BiblePalette {
    static let background = Color(red: 16/255, green: 26/255, blue: 49/255)
    static let card = Color(red: 25/255, green: 39/255, blue: 66/255)
    static let gold = Color(red: 200/255, green: 169/255, blue: 106/255)
    static let muted = Color(red: 190/255, green: 197/255, blue: 210/255)
}

private struct BibleBook: Identifiable, Hashable {
    let name: String
    let slug: String
    let chapterCount: Int
    let sourceCode: String?
    let file: String?
    let sourceType: String?
    var id: String { slug }
}

private struct BibleVerse: Identifiable {
    let number: Int
    let text: String
    var id: Int { number }
}

private struct BibleChapter {
    let number: Int
    let verses: [BibleVerse]
}

struct ParishBibleView: View {
    let language: ParishLanguage
    @State private var books: [BibleBook] = []
    @State private var selectedBook: BibleBook?
    @State private var chapterNumber = 1
    @State private var verses: [BibleVerse] = []
    @State private var loadedBooks: [String: [BibleChapter]] = [:]
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var searchText = ""

    private var isRTL: Bool { language == .arabic }
    private var filteredBooks: [BibleBook] {
        guard !searchText.isEmpty else { return books }
        return books.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if books.isEmpty && isLoading {
                ProgressView().tint(BiblePalette.gold).frame(maxWidth: .infinity)
            } else {
                Text(language == .arabic ? "أسفار الكتاب المقدس" : language == .french ? "Livres de la Bible" : language == .italian ? "Libri della Bibbia" : "Books of the Bible")
                    .font(.headline).foregroundStyle(BiblePalette.gold)
                TextField(language == .arabic ? "ابحث عن سفر" : language == .french ? "Rechercher un livre" : language == .italian ? "Cerca un libro" : "Search books", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                if !books.isEmpty {
                    Picker(language == .arabic ? "السفر" : language == .french ? "Livre" : language == .italian ? "Libro" : "Book", selection: Binding(
                        get: { selectedBook?.slug ?? books.first?.slug ?? "" },
                        set: { slug in
                            if let book = books.first(where: { $0.slug == slug }) {
                                selectedBook = book
                                chapterNumber = 1
                                Task { await loadChapter() }
                            }
                        }
                    )) {
                        ForEach(filteredBooks) { book in Text(book.name).tag(book.slug) }
                    }
                    .tint(BiblePalette.gold)
                    if let book = selectedBook {
                        HStack {
                            Text(book.name).font(.title3.bold()).foregroundStyle(.white)
                            Spacer()
                            Menu {
                                ForEach(1...max(1, book.chapterCount), id: \.self) { number in
                                    Button("\(number)") {
                                        chapterNumber = number
                                        Task { await loadChapter() }
                                    }
                                }
                            } label: {
                                Label("\(language == .arabic ? "الإصحاح" : language == .french ? "Chapitre" : language == .italian ? "Capitolo" : "Chapter") \(chapterNumber)", systemImage: "chevron.down")
                                    .font(.subheadline.bold()).foregroundStyle(BiblePalette.gold)
                            }
                        }
                        HStack {
                            Button { chapterNumber = max(1, chapterNumber - 1); Task { await loadChapter() } } label: {
                                Label(language == .arabic ? "السابق" : language == .french ? "Précédent" : language == .italian ? "Precedente" : "Previous", systemImage: "chevron.left")
                            }.disabled(chapterNumber <= 1)
                            Spacer()
                            Button { chapterNumber = min(book.chapterCount, chapterNumber + 1); Task { await loadChapter() } } label: {
                                Label(language == .arabic ? "التالي" : language == .french ? "Suivant" : language == .italian ? "Successivo" : "Next", systemImage: "chevron.right")
                            }.disabled(chapterNumber >= book.chapterCount)
                        }
                        .font(.caption.bold()).tint(BiblePalette.gold)
                    }
                }
            }
            if isLoading && !verses.isEmpty { ProgressView().tint(BiblePalette.gold) }
            if let errorMessage {
                Text(errorMessage).font(.footnote).foregroundStyle(.orange)
            }
            if verses.isEmpty && !isLoading && errorMessage == nil {
                Text(language == .arabic ? "اختر سفراً لبدء القراءة." : language == .french ? "Choisissez un livre pour commencer." : language == .italian ? "Scegli un libro per iniziare." : "Choose a book to begin reading.")
                    .foregroundStyle(BiblePalette.muted)
            }
            LazyVStack(alignment: .leading, spacing: 13) {
                ForEach(verses) { verse in
                    HStack(alignment: .firstTextBaseline, spacing: 9) {
                        Text("\(verse.number)").font(.caption.bold()).foregroundStyle(BiblePalette.gold)
                        Text(verse.text).font(.body).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: isRTL ? .trailing : .leading)
                    .environment(\.layoutDirection, isRTL ? .rightToLeft : .leftToRight)
                    Divider().overlay(BiblePalette.gold.opacity(0.15))
                }
            }
        }
        .padding(15)
        .background(BiblePalette.card, in: RoundedRectangle(cornerRadius: 16))
        .environment(\.layoutDirection, isRTL ? .rightToLeft : .leftToRight)
        .task { await loadIndex() }
    }

    private func bundledBibleData(path: String) throws -> Data {
        let components = path.split(separator: "/")
        guard let file = components.last else { throw BibleLoadError.bookUnavailable }
        let directory = components.dropLast().joined(separator: "/")
        let name = String(file).replacingOccurrences(of: ".json", with: "")
        guard let url = Bundle.main.url(forResource: name, withExtension: "json", subdirectory: directory) else {
            throw BibleLoadError.bookUnavailable
        }
        return try Data(contentsOf: url)
    }

    @MainActor
    private func loadIndex() async {
        guard books.isEmpty else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let data: Data
            if language == .arabic {
                data = try bundledBibleData(path: "ar/index.json")
            } else {
                let lang = language.rawValue
                let url = URL(string: "https://raw.githubusercontent.com/danatstores-wq/Notre-Dame-du-Secours/main/bibles/\(lang)/index.json")!
                let (remoteData, _) = try await URLSession.shared.data(from: url)
                data = remoteData
            }
            guard let rows = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { throw BibleLoadError.invalidIndex }
            let parsed = rows.compactMap { row -> BibleBook? in
                let slug = row["slug"] as? String ?? row["s"] as? String
                let name = row["nativeName"] as? String ?? row["name"] as? String ?? row["n"] as? String
                let count = row["chapterCount"] as? Int ?? row["c"] as? Int
                guard let slug, let name, let count, count > 0 else { return nil }
                return BibleBook(name: name, slug: slug, chapterCount: count,
                                 sourceCode: row["sourceCode"] as? String,
                                 file: row["file"] as? String,
                                 sourceType: row["sourceType"] as? String)
            }
            guard parsed.count >= 70 else { throw BibleLoadError.invalidIndex }
            books = parsed
            selectedBook = parsed.first
            chapterNumber = 1
            await loadChapter()
        } catch {
            errorMessage = localizedError
        }
    }

    @MainActor
    private func loadChapter() async {
        guard let book = selectedBook else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let parsedChapters: [BibleChapter]
            if let cached = loadedBooks[book.slug] {
                parsedChapters = cached
            } else {
                let data: Data
                if language == .arabic {
                    if book.sourceType == "catholic", let file = book.file {
                        data = try bundledBibleData(path: "ar/\(file)")
                    } else if let code = book.sourceCode {
                        data = try bundledBibleData(path: "ar/books/\(code).json")
                    } else { throw BibleLoadError.bookUnavailable }
                } else {
                    let url = URL(string: "https://raw.githubusercontent.com/danatstores-wq/Notre-Dame-du-Secours/main/bibles/\(language.rawValue)/books/\(book.slug).json")!
                    (data, _) = try await URLSession.shared.data(from: url)
                }
                guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let rawChapters = root["chapters"] as? [Any],
                      rawChapters.count == book.chapterCount else { throw BibleLoadError.bookUnavailable }
                parsedChapters = rawChapters.enumerated().map { chapterIndex, rawChapter in
                    let rawVerses: [Any]
                    if let chapter = rawChapter as? [String: Any], let list = chapter["verses"] as? [Any] {
                        rawVerses = list
                    } else if let list = rawChapter as? [Any] {
                        rawVerses = list
                    } else { return BibleChapter(number: chapterIndex + 1, verses: []) }
                    let items = rawVerses.enumerated().compactMap { verseIndex, item -> BibleVerse? in
                        if let text = item as? String { return BibleVerse(number: verseIndex + 1, text: text) }
                        guard let row = item as? [String: Any] else { return nil }
                        let text = row["text"] as? String ?? row["t"] as? String ?? ""
                        let number = row["verse"] as? Int ?? row["number"] as? Int ?? verseIndex + 1
                        return text.isEmpty ? nil : BibleVerse(number: number, text: text)
                    }
                    return BibleChapter(number: chapterIndex + 1, verses: items)
                }
                guard parsedChapters.allSatisfy({ !$0.verses.isEmpty }) else { throw BibleLoadError.bookUnavailable }
                loadedBooks[book.slug] = parsedChapters
            }
            guard chapterNumber > 0, chapterNumber <= parsedChapters.count else { throw BibleLoadError.bookUnavailable }
            verses = parsedChapters[chapterNumber - 1].verses
        } catch {
            verses = []
            errorMessage = localizedError
        }
    }

    private var localizedError: String {
        switch language {
        case .arabic: return "تعذّر تحميل هذا الإصحاح. تحقّق من اتصال الإنترنت وحاول مجدداً."
        case .french: return "Impossible de charger ce chapitre. Vérifiez votre connexion et réessayez."
        case .italian: return "Impossibile caricare il capitolo. Controlla la connessione e riprova."
        case .english: return "Could not load this chapter. Check your internet connection and try again."
        }
    }
}

private enum BibleLoadError: Error { case invalidIndex, bookUnavailable }

private struct RosaryMystery: Identifiable {
    let id: String
    let name: [String: String]
    let days: [String]
    let episodes: [[String: String]]
}

private struct RosaryPayload {
    let mysteries: [RosaryMystery]
    let sequence: [[String: Any]]
}

struct ParishRosaryView: View {
    let language: ParishLanguage
    @State private var mysteries: [RosaryMystery] = []
    @State private var sequence: [[String: Any]] = []
    @State private var selectedMystery = 0
    @State private var completedDecades = 0

    private var lang: String { language.rawValue }
    private var todayMystery: Int {
        let weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
        let today = weekdays[Calendar.current.component(.weekday, from: Date()) - 1]
        return mysteries.firstIndex(where: { $0.days.contains(today) }) ?? 0
    }
    private func localized(_ values: [String: String]) -> String { values[lang] ?? values["en"] ?? "" }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(language == .arabic ? "أسرار المسبحة الوردية" : language == .french ? "Les mystères du chapelet" : language == .italian ? "I misteri del Rosario" : "Rosary Mysteries")
                .font(.headline).foregroundStyle(BiblePalette.gold)
            if mysteries.isEmpty {
                ProgressView().tint(BiblePalette.gold)
            } else {
                Picker(language == .arabic ? "الأسرار" : language == .french ? "Mystères" : language == .italian ? "Misteri" : "Mysteries", selection: $selectedMystery) {
                    ForEach(Array(mysteries.enumerated()), id: \.offset) { index, mystery in
                        Text(localized(mystery.name)).tag(index)
                    }
                }.tint(BiblePalette.gold)
                if let mystery = mysteries[safe: selectedMystery] {
                    Text(localized(mystery.name)).font(.title3.bold()).foregroundStyle(.white)
                    Text(language == .arabic ? "أسرار اليوم" : language == .french ? "Mystères du jour" : language == .italian ? "Misteri del giorno" : "Today's mysteries")
                        .font(.caption.bold()).foregroundStyle(BiblePalette.gold)
                    if selectedMystery == todayMystery {
                        Text(language == .arabic ? "هذه هي أسرار اليوم." : language == .french ? "Ce sont les mystères du jour." : language == .italian ? "Questi sono i misteri del giorno." : "These are today's mysteries.")
                            .font(.caption).foregroundStyle(BiblePalette.muted)
                    }
                    ForEach(Array(mystery.episodes.enumerated()), id: \.offset) { index, episode in
                        HStack(alignment: .top, spacing: 10) {
                            Text("\(index + 1)").font(.caption.bold()).foregroundStyle(BiblePalette.background)
                                .frame(width: 25, height: 25).background(BiblePalette.gold, in: Circle())
                            Text(localized(episode)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                            Spacer()
                        }
                        .padding(11).background(BiblePalette.background, in: RoundedRectangle(cornerRadius: 10))
                    }
                    Divider().overlay(BiblePalette.gold.opacity(0.3))
                    Text(language == .arabic ? "تتابع الصلاة" : language == .french ? "Déroulement de la prière" : language == .italian ? "Sequenza della preghiera" : "Prayer sequence")
                        .font(.headline).foregroundStyle(BiblePalette.gold)
                    ForEach(Array(sequence.enumerated()), id: \.offset) { _, step in
                        if let label = step["label"] as? [String: String] {
                            Text(localized(label)).font(.subheadline).foregroundStyle(.white)
                                .padding(.vertical, 5)
                        }
                    }
                    if let decade = sequence.first(where: { ($0["id"] as? String) == "decade" }),
                       let steps = decade["steps"] as? [[String: Any]] {
                        ForEach(Array(steps.enumerated()), id: \.offset) { _, step in
                            if (step["type"] as? String) == "mystery" {
                                Label(language == .arabic ? "تأمل في السر المختار" : language == .french ? "Méditer le mystère choisi" : language == .italian ? "Medita sul mistero scelto" : "Meditate on the selected mystery", systemImage: "cross")
                                    .font(.subheadline).foregroundStyle(BiblePalette.gold).padding(.vertical, 4)
                            } else if let label = step["label"] as? [String: String] {
                                let count = step["count"] as? Int
                                HStack {
                                    Text(localized(label)).font(.subheadline).foregroundStyle(.white)
                                    if let count { Text("×\\(count)").font(.caption.bold()).foregroundStyle(BiblePalette.gold) }
                                }
                                .padding(.vertical, 4)
                                if let prayerValues = step["text"] as? [String: String] {
                                    let prayerText = localized(prayerValues)
                                    if !prayerText.isEmpty {
                                        Text(prayerText).font(.footnote).foregroundStyle(BiblePalette.muted)
                                    }
                                }
                            }
                        }
                    }
                    Text(language == .arabic ? "تظهر أسماء الصلوات والتأملات المتاحة. النصوص الكاملة والتسجيلات الصوتية تضاف بعد مراجعتها واعتمادها من الرعية." : language == .french ? "Les noms des prières et méditations disponibles sont affichés. Les textes complets et les enregistrements seront ajoutés après vérification et approbation de la paroisse." : language == .italian ? "Sono mostrati i nomi delle preghiere e meditazioni disponibili. I testi completi e le registrazioni saranno aggiunti dopo la revisione e l’approvazione della parrocchia." : "Available prayer and meditation names are shown. Full prayer texts and audio recordings will be added after parish review and approval.")
                        .font(.caption).foregroundStyle(BiblePalette.muted)
                    HStack {
                        Text(language == .arabic ? "العشرات المكتملة" : language == .french ? "Dizaines terminées" : language == .italian ? "Decine completate" : "Completed decades")
                            .font(.caption).foregroundStyle(BiblePalette.muted)
                        Spacer()
                        Text("\(completedDecades)/5").font(.caption.bold()).foregroundStyle(BiblePalette.gold)
                    }
                    ProgressView(value: Double(completedDecades), total: 5).tint(BiblePalette.gold)
                    HStack {
                        Button(language == .arabic ? "إعادة" : language == .french ? "Réinitialiser" : language == .italian ? "Azzera" : "Reset") { completedDecades = 0 }
                            .buttonStyle(.bordered).tint(BiblePalette.gold)
                        Spacer()
                        Button(language == .arabic ? "إتمام عشرة" : language == .french ? "Terminer une dizaine" : language == .italian ? "Completa una decina" : "Complete decade") { completedDecades = min(5, completedDecades + 1) }
                            .buttonStyle(.borderedProminent).tint(BiblePalette.gold).disabled(completedDecades >= 5)
                    }
                }
            }
        }
        .padding(15)
        .background(BiblePalette.card, in: RoundedRectangle(cornerRadius: 16))
        .environment(\.layoutDirection, language == .arabic ? .rightToLeft : .leftToRight)
        .task { loadRosary() }
    }

    private func loadRosary() {
        guard let url = Bundle.main.url(forResource: "rosary", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawMysteries = root["mysteries"] as? [[String: Any]],
              let rawSequence = root["prayerSequence"] as? [[String: Any]] else { return }
        mysteries = rawMysteries.compactMap { row in
            guard let id = row["id"] as? String,
                  let name = row["name"] as? [String: String],
                  let days = row["days"] as? [String],
                  let episodes = row["episodes"] as? [[String: String]] else { return nil }
            return RosaryMystery(id: id, name: name, days: days, episodes: episodes)
        }
        sequence = rawSequence
        selectedMystery = todayMystery
    }
}

private extension Collection {
    subscript(safe index: Index) -> Element? { indices.contains(index) ? self[index] : nil }
}
