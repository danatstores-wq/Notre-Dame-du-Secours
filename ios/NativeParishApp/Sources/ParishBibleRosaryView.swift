import AVFoundation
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
            // All four Catholic Bible indexes are bundled so browsing works offline.
            data = try bundledBibleData(path: "\(language.rawValue)/index.json")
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
                    // French, Italian, and English books are bundled under their
                    // language folders; no network request is needed to read them.
                    data = try bundledBibleData(path: "\(language.rawValue)/books/\(book.slug).json")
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
        case .arabic: return "تعذّر تحميل هذا الإصحاح. حاول مجدداً."
        case .french: return "Impossible de charger ce chapitre. Veuillez réessayer."
        case .italian: return "Impossibile caricare il capitolo. Riprova."
        case .english: return "Could not load this chapter. Please try again."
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

private struct RosaryStep: Identifiable {
    enum Kind: Equatable { case prayer, mystery, optional, closing }
    let id: Int
    let kind: Kind
    let section: String
    let title: String
    let detail: String?
    let audioFile: String?
    let decade: Int?
    let bead: Int?
}

@MainActor
private final class RosaryAudioPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var isPlaying = false
    @Published private(set) var isPaused = false
    @Published private(set) var currentTime: Double = 0
    @Published private(set) var duration: Double = 0
    private var player: AVAudioPlayer?
    private var continuation: CheckedContinuation<Void, Error>?
    private var progressTimer: Timer?

    func play(url: URL) async throws {
        stop()
        try await withCheckedThrowingContinuation { pending in
            continuation = pending
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playback, mode: .spokenAudio)
                try session.setActive(true)
                let audio = try AVAudioPlayer(contentsOf: url)
                player = audio
                audio.delegate = self
                duration = audio.duration
                currentTime = 0
                isPaused = false
                isPlaying = audio.play()
                if isPlaying { startProgressTimer() }
                if !isPlaying { finish(error: RosaryPlaybackError.failed) }
            } catch {
                finish(error: error)
            }
        }
    }

    func pause() {
        guard let player, isPlaying else { return }
        player.pause()
        isPlaying = false
        isPaused = true
        refreshProgress()
    }

    func resume() {
        guard let player, isPaused else { return }
        isPlaying = player.play()
        isPaused = false
        if isPlaying { startProgressTimer() }
    }

    func seek(to time: Double) {
        guard let player else { return }
        player.currentTime = min(max(0, time), player.duration)
        refreshProgress()
    }

    func stop() {
        progressTimer?.invalidate()
        progressTimer = nil
        player?.stop()
        player = nil
        isPlaying = false
        isPaused = false
        currentTime = 0
        duration = 0
        let pending = continuation
        continuation = nil
        pending?.resume(throwing: CancellationError())
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.finish(error: flag ? nil : RosaryPlaybackError.failed)
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor [weak self] in
            self?.finish(error: error ?? RosaryPlaybackError.failed)
        }
    }

    private func startProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshProgress() }
        }
    }

    private func refreshProgress() {
        guard let player else { return }
        currentTime = player.currentTime
        duration = player.duration
        if player.currentTime >= player.duration && !player.isPlaying && !isPaused {
            progressTimer?.invalidate()
            progressTimer = nil
        }
    }

    private func finish(error: Error?) {
        progressTimer?.invalidate()
        progressTimer = nil
        player = nil
        isPlaying = false
        isPaused = false
        currentTime = 0
        duration = 0
        let pending = continuation
        continuation = nil
        if let error { pending?.resume(throwing: error) } else { pending?.resume() }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

private enum RosaryPlaybackError: LocalizedError {
    case failed
    case missing
    var errorDescription: String? {
        switch self {
        case .failed: return "Audio playback failed."
        case .missing: return "The selected prayer recording is not included in this build."
        }
    }
}

struct ParishRosaryView: View {
    let language: ParishLanguage
    @EnvironmentObject private var favorites: ParishFavoritesStore
    @StateObject private var audio = RosaryAudioPlayer()
    @State private var mysteries: [RosaryMystery] = []
    @State private var selectedMystery = 0
    @State private var steps: [RosaryStep] = []
    @State private var stepIndex = 0
    @State private var isAutoPlaying = false
    @State private var autoTask: Task<Void, Never>?
    @State private var playbackTask: Task<Void, Never>?
    @State private var status = ""

    private var lang: String { language.rawValue }
    private var isRTL: Bool { language == .arabic }
    private var todayMystery: Int {
        let weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
        let today = weekdays[Calendar.current.component(.weekday, from: Date()) - 1]
        return mysteries.firstIndex(where: { $0.days.contains(today) }) ?? 0
    }
    private func localized(_ values: [String: String]) -> String {
        values[lang] ?? values["en"] ?? values["ar"] ?? ""
    }
    private var currentStep: RosaryStep? {
        steps.indices.contains(stepIndex) ? steps[stepIndex] : nil
    }

    private func word(_ ar: String, _ fr: String, _ it: String, _ en: String) -> String {
        switch language {
        case .arabic: return ar
        case .french: return fr
        case .italian: return it
        case .english: return en
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(word("المسبحة الوردية", "Le Saint Rosaire", "Il Santo Rosario", "The Holy Rosary"))
                .font(.headline).foregroundStyle(BiblePalette.gold)

            if mysteries.isEmpty {
                ProgressView().tint(BiblePalette.gold)
            } else if steps.isEmpty {
                mysterySelection
            } else if let step = currentStep {
                guidedPrayer(step)
            } else {
                completionView
            }
        }
        .padding(15)
        .background(BiblePalette.card, in: RoundedRectangle(cornerRadius: 16))
        .environment(\.layoutDirection, isRTL ? .rightToLeft : .leftToRight)
        .task { loadRosary() }
        .onDisappear { stopPlayback() }
    }

    private var mysterySelection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(word("اختر أسرار اليوم أو أي مجموعة", "Choisissez les mystères du jour ou un autre groupe", "Scegli i misteri del giorno o un altro gruppo", "Choose today's mysteries or another set"))
                .font(.subheadline).foregroundStyle(BiblePalette.muted)
            ForEach(Array(mysteries.enumerated()), id: \.offset) { index, mystery in
                HStack(alignment: .top, spacing: 8) {
                    Button {
                        selectedMystery = index
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(localized(mystery.name)).font(.headline)
                                Spacer()
                                if index == todayMystery {
                                    Text(word("أسرار اليوم", "Aujourd’hui", "Oggi", "Today"))
                                        .font(.caption.bold()).foregroundStyle(BiblePalette.gold)
                                }
                                if index == selectedMystery {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(BiblePalette.gold)
                                }
                            }
                            ForEach(Array(mystery.episodes.enumerated()), id: \.offset) { episodeIndex, episode in
                                Text("\(episodeIndex + 1). \(localized(episode))")
                                    .font(.caption).foregroundStyle(BiblePalette.muted)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        let codes = ["ar", "fr", "it", "en"]
                        let details = Dictionary(uniqueKeysWithValues: codes.map { code in
                            (code, mystery.episodes.enumerated().map { "\($0.offset + 1). \($0.element[code] ?? $0.element["en"] ?? "")" }.joined(separator: "\n\n"))
                        })
                        favorites.toggle(ParishFavoritePrayer(
                            id: "rosary|\(mystery.id)",
                            title: mystery.name,
                            text: details,
                            categoryTitle: [
                                "ar": "أسرار المسبحة الوردية",
                                "fr": "Mystères du Rosaire",
                                "it": "Misteri del Rosario",
                                "en": "Rosary Mysteries"
                            ],
                            kind: "rosary"
                        ))
                    } label: {
                        Image(systemName: favorites.contains("rosary|\(mystery.id)") ? "star.fill" : "star")
                            .font(.title3)
                            .foregroundStyle(BiblePalette.gold)
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(favorites.contains("rosary|\(mystery.id)")
                        ? word("إزالة من المفضلة", "Retirer des favoris", "Rimuovi dai preferiti", "Remove from favorites")
                        : word("إضافة إلى المفضلة", "Ajouter aux favoris", "Aggiungi ai preferiti", "Add to favorites"))
                }
                .padding(12)
                .background(BiblePalette.background, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(index == selectedMystery ? BiblePalette.gold : .clear, lineWidth: 1.5))
            }
            Button {
                buildGuide()
            } label: {
                Label(word("ابدأ الصلاة", "Commencer la prière", "Inizia la preghiera", "Begin the Rosary"), systemImage: "play.fill")
                    .font(.subheadline.bold()).frame(maxWidth: .infinity).padding(13)
            }
            .buttonStyle(.borderedProminent).tint(BiblePalette.gold)
        }
    }

    private func guidedPrayer(_ step: RosaryStep) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(step.section).font(.caption.bold()).foregroundStyle(BiblePalette.gold)
                Spacer()
                Text("\(stepIndex + 1)/\(steps.count)").font(.caption.monospacedDigit()).foregroundStyle(BiblePalette.muted)
            }
            ProgressView(value: Double(stepIndex + 1), total: Double(max(steps.count, 1))).tint(BiblePalette.gold)

            if let decade = step.decade {
                decadeProgress(decade: decade, bead: step.bead)
                rosaryDiagram(decade: decade, bead: step.bead)
            }

            VStack(spacing: 10) {
                Image(systemName: step.kind == .mystery ? "cross.circle" : "hands.sparkles")
                    .font(.system(size: 34)).foregroundStyle(BiblePalette.gold)
                Text(step.title).font(.title3.bold()).foregroundStyle(.white).multilineTextAlignment(.center)
                if let detail = step.detail, !detail.isEmpty {
                    Text(detail).font(.body).foregroundStyle(BiblePalette.muted).multilineTextAlignment(.center)
                }
                if step.kind == .optional {
                    Text(word("صلاة اختيارية", "Prière facultative", "Preghiera facoltativa", "Optional prayer"))
                        .font(.caption.bold()).foregroundStyle(BiblePalette.gold)
                }
            }
            .frame(maxWidth: .infinity).padding(.vertical, 20)
            .background(BiblePalette.background, in: RoundedRectangle(cornerRadius: 14))

            if step.audioFile != nil {
                VStack(spacing: 8) {
                    Slider(value: Binding(
                        get: { audio.currentTime },
                        set: { audio.seek(to: $0) }
                    ), in: 0...max(audio.duration, 1))
                    .tint(BiblePalette.gold)
                    HStack {
                        Text(audioTime(audio.currentTime))
                        Spacer()
                        Text(audioTime(audio.duration))
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(BiblePalette.muted)
                    HStack(spacing: 10) {
                        Button {
                            if audio.isPaused { audio.resume() }
                            else if audio.isPlaying { audio.pause() }
                            else { playCurrentAudio() }
                        } label: {
                            Label(
                                audio.isPlaying ? word("إيقاف مؤقت", "Pause", "Pausa", "Pause") :
                                    audio.isPaused ? word("استئناف", "Reprendre", "Riprendi", "Resume") :
                                    word("تشغيل الصلاة", "Écouter", "Ascolta", "Play prayer"),
                                systemImage: audio.isPlaying ? "pause.fill" : "play.fill"
                            )
                        }
                        .buttonStyle(.bordered).tint(BiblePalette.gold)
                        Button { audio.stop() } label: {
                            Label(word("إيقاف", "Arrêter", "Ferma", "Stop"), systemImage: "stop.fill")
                        }
                        .buttonStyle(.bordered).tint(BiblePalette.gold)
                    }
                }
            }

            if !status.isEmpty {
                Text(status).font(.caption).foregroundStyle(BiblePalette.muted)
            }

            Toggle(word("تشغيل تلقائي متتابع", "Lecture automatique", "Riproduzione automatica", "Automatic guided playback"), isOn: Binding(
                get: { isAutoPlaying },
                set: { enabled in enabled ? startAutoPlayback() : stopAutoPlayback() }
            ))
            .font(.subheadline).tint(BiblePalette.gold)

            HStack {
                Button {
                    move(to: max(0, stepIndex - 1))
                } label: {
                    Label(word("السابق", "Précédent", "Precedente", "Previous"), systemImage: "chevron.left")
                }
                .disabled(stepIndex == 0)
                .buttonStyle(.bordered).tint(BiblePalette.gold)
                Spacer()
                Button {
                    move(to: stepIndex + 1)
                } label: {
                    Label(stepIndex == steps.count - 1 ? word("إنهاء", "Terminer", "Fine", "Finish") : word("التالي", "Suivant", "Successivo", "Next"), systemImage: "chevron.right")
                }
                .buttonStyle(.borderedProminent).tint(BiblePalette.gold)
            }
            Button(word("العودة إلى اختيار الأسرار", "Choisir d’autres mystères", "Scegli altri misteri", "Choose another mystery set")) {
                stopPlayback()
                steps = []
                stepIndex = 0
            }
            .font(.caption).foregroundStyle(BiblePalette.muted)
            .frame(maxWidth: .infinity)
        }
    }

    private func decadeProgress(decade: Int, bead: Int?) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(word("العشرة", "Dizaine", "Decina", "Decade") + " \(decade)/5")
                .font(.caption.bold()).foregroundStyle(BiblePalette.gold)
            HStack(spacing: 5) {
                ForEach(0..<10, id: \.self) { index in
                    Circle()
                        .fill(index < (bead ?? 0) ? BiblePalette.gold : BiblePalette.muted.opacity(0.25))
                        .frame(width: 12, height: 12)
                }
            }
            HStack(spacing: 5) {
                ForEach(1...5, id: \.self) { number in
                    Capsule()
                        .fill(number < decade ? BiblePalette.gold : (number == decade ? BiblePalette.gold.opacity(0.7) : BiblePalette.muted.opacity(0.2)))
                        .frame(height: 5)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func rosaryDiagram(decade: Int, bead: Int?) -> some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            let center = CGPoint(x: width * 0.5, y: height * 0.47)
            let radiusX = width * 0.39
            let radiusY = height * 0.34
            ZStack {
                Ellipse()
                    .stroke(BiblePalette.muted.opacity(0.35), lineWidth: 2)
                    .frame(width: radiusX * 2, height: radiusY * 2)
                    .position(center)
                ForEach(0..<50, id: \.self) { index in
                    let angle = Double(index) * 2 * Double.pi / 50 - Double.pi / 2
                    let x = center.x + radiusX * cos(angle)
                    let y = center.y + radiusY * sin(angle)
                    let beadDecade = index / 10 + 1
                    let beadNumber = index % 10 + 1
                    let completed = beadDecade < decade || (beadDecade == decade && beadNumber <= (bead ?? 0))
                    Circle()
                        .fill(completed ? BiblePalette.gold : BiblePalette.muted.opacity(0.45))
                        .frame(width: beadDecade == decade ? 9 : 7, height: beadDecade == decade ? 9 : 7)
                        .overlay(Circle().stroke(BiblePalette.background, lineWidth: 1))
                        .position(x: x, y: y)
                }
                VStack(spacing: 3) {
                    Image(systemName: "cross.fill")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(BiblePalette.gold)
                    Text(word("الصليب", "Croix", "Croce", "Cross"))
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(BiblePalette.muted)
                }
                .position(x: center.x, y: height * 0.91)
                Path { path in
                    path.move(to: CGPoint(x: center.x, y: center.y + radiusY))
                    path.addLine(to: CGPoint(x: center.x, y: height * 0.79))
                }
                .stroke(BiblePalette.muted.opacity(0.45), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                Circle()
                    .fill(BiblePalette.gold.opacity(0.85))
                    .frame(width: 9, height: 9)
                    .position(x: center.x, y: height * 0.79)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: 190)
        .padding(.horizontal, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(word("رسم توضيحي للمسبحة الوردية مع تمييز التقدم الحالي", "Schéma du chapelet indiquant la progression", "Schema del rosario con avanzamento evidenziato", "Rosary diagram showing current prayer progress"))
    }

    private var completionView: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.seal.fill").font(.system(size: 48)).foregroundStyle(BiblePalette.gold)
            Text(word("اكتملت المسبحة الوردية", "Le Rosaire est terminé", "Il Rosario è completo", "The Rosary is complete"))
                .font(.title3.bold()).foregroundStyle(.white)
            Button(word("إعادة الصلاة", "Recommencer", "Ricomincia", "Pray again")) { buildGuide() }
                .buttonStyle(.borderedProminent).tint(BiblePalette.gold)
            Button(word("اختيار أسرار أخرى", "Choisir d’autres mystères", "Scegli altri misteri", "Choose another set")) { steps = [] }
                .buttonStyle(.bordered).tint(BiblePalette.gold)
        }.frame(maxWidth: .infinity).padding(.vertical, 20)
    }

    private func loadRosary() {
        guard mysteries.isEmpty,
              let url = Bundle.main.url(forResource: "rosary", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawMysteries = root["mysteries"] as? [[String: Any]] else { return }
        mysteries = rawMysteries.compactMap { row in
            guard let id = row["id"] as? String,
                  let name = row["name"] as? [String: String],
                  let days = row["days"] as? [String],
                  let episodes = row["episodes"] as? [[String: String]] else { return nil }
            return RosaryMystery(id: id, name: name, days: days, episodes: episodes)
        }
        selectedMystery = mysteries.firstIndex(where: { $0.days.contains(todayWeekday) }) ?? 0
    }

    private var todayWeekday: String {
        let days = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
        return days[Calendar.current.component(.weekday, from: Date()) - 1]
    }

    private func buildGuide() {
        guard mysteries.indices.contains(selectedMystery) else { return }
        stopPlayback()
        let selected = mysteries[selectedMystery]
        var result: [RosaryStep] = []
        var nextID = 0
        func add(_ kind: RosaryStep.Kind, _ section: String, _ title: String, _ detail: String? = nil, _ audioFile: String? = nil, _ decade: Int? = nil, _ bead: Int? = nil) {
            result.append(RosaryStep(id: nextID, kind: kind, section: section, title: title, detail: detail, audioFile: audioFile, decade: decade, bead: bead))
            nextID += 1
        }
        let opening = word("الصلاة الافتتاحية", "Prières d’ouverture", "Preghiere iniziali", "Opening prayers")
        let decadeLabel = word("العشرة", "Dizaine", "Decina", "Decade")
        let closing = word("الصلاة الختامية", "Prière finale", "Preghiera finale", "Closing prayer")
        let labels: [(String, String)] = [
            ("sign-of-the-cross", "sign-of-the-cross.wav"),
            ("creed", "apostles-creed.wav"),
            ("our-father-opening", "our-father.wav"),
            ("hail-mary-opening-1", "hail-mary.wav"),
            ("hail-mary-opening-2", "hail-mary.wav"),
            ("hail-mary-opening-3", "hail-mary.wav"),
            ("glory-be-opening", "glory-be.wav")
        ]
        let root = loadSequence()
        for (id, audioFile) in labels {
            let title = sequenceLabel(id, in: root)
            add(.prayer, opening, title, nil, audioFile)
        }
        for decade in 1...5 {
            let episode = localized(selected.episodes[decade - 1])
            add(.mystery, "\(decadeLabel) \(decade)", word("تأمل في السر", "Méditation du mystère", "Meditazione del mistero", "Meditate on the mystery"), episode, nil, decade, 0)
            add(.prayer, "\(decadeLabel) \(decade)", sequenceLabel("our-father", in: root), nil, "our-father.wav", decade, 0)
            for bead in 1...10 {
                add(.prayer, "\(decadeLabel) \(decade)", sequenceLabel("hail-mary", in: root), nil, "hail-mary.wav", decade, bead)
            }
            add(.prayer, "\(decadeLabel) \(decade)", sequenceLabel("glory-be", in: root), nil, "glory-be.wav", decade, 10)
            add(.optional, "\(decadeLabel) \(decade)", sequenceLabel("fatima-prayer", in: root), sequenceText("fatima-prayer", in: root), language == .arabic ? "fatima-prayer.wav" : "fatima-pray.wav", decade, 10)
        }
        add(.closing, closing, sequenceLabel("closing", in: root))
        steps = result
        stepIndex = 0
        status = ""
    }

    private func loadSequence() -> [[String: Any]] {
        guard let url = Bundle.main.url(forResource: "rosary", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        return root["prayerSequence"] as? [[String: Any]] ?? []
    }

    private func sequenceLabel(_ id: String, in rows: [[String: Any]]) -> String {
        let item = rows.first(where: { ($0["id"] as? String) == id })
            ?? rows.flatMap { $0["steps"] as? [[String: Any]] ?? [] }.first(where: { ($0["id"] as? String) == id })
        return localized(item?["label"] as? [String: String] ?? [:])
    }

    private func sequenceText(_ id: String, in rows: [[String: Any]]) -> String? {
        let item = rows.flatMap { $0["steps"] as? [[String: Any]] ?? [] }.first(where: { ($0["id"] as? String) == id })
        return localized(item?["text"] as? [String: String] ?? [:])
    }

    private func move(to index: Int) {
        audio.stop()
        playbackTask?.cancel()
        playbackTask = nil
        if index >= steps.count {
            stopAutoPlayback()
            stepIndex = steps.count
        } else {
            stepIndex = max(0, index)
        }
    }

    private func audioURL(_ file: String) throws -> URL {
        guard let url = Bundle.main.url(forResource: file.replacingOccurrences(of: ".wav", with: ""), withExtension: "wav", subdirectory: "audio/\(lang)/rosary") else {
            throw RosaryPlaybackError.missing
        }
        return url
    }

    private func audioTime(_ seconds: Double) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "0:00" }
        let total = Int(seconds.rounded(.down))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    private func playCurrentAudio() {
        guard let file = currentStep?.audioFile else { return }
        playbackTask?.cancel()
        playbackTask = Task {
            do {
                try await audio.play(url: audioURL(file))
                status = ""
            } catch is CancellationError {
                // User stopped or navigated to another prayer.
            } catch {
                status = error.localizedDescription
            }
        }
    }

    private func startAutoPlayback() {
        guard !steps.isEmpty else { return }
        stopAutoPlayback()
        isAutoPlaying = true
        autoTask = Task {
            while !Task.isCancelled && isAutoPlaying && stepIndex < steps.count {
                let step = steps[stepIndex]
                do {
                    if let file = step.audioFile {
                        try await audio.play(url: audioURL(file))
                    } else {
                        try await Task.sleep(nanoseconds: 7_000_000_000)
                    }
                } catch is CancellationError {
                    break
                } catch {
                    status = error.localizedDescription
                    isAutoPlaying = false
                    break
                }
                guard !Task.isCancelled && isAutoPlaying else { break }
                stepIndex += 1
            }
            if stepIndex >= steps.count { isAutoPlaying = false }
        }
    }

    private func stopAutoPlayback() {
        isAutoPlaying = false
        autoTask?.cancel()
        autoTask = nil
        audio.stop()
    }

    private func stopPlayback() {
        stopAutoPlayback()
        playbackTask?.cancel()
        playbackTask = nil
    }
}

private extension Collection {
    subscript(safe index: Index) -> Element? { indices.contains(index) ? self[index] : nil }
}
