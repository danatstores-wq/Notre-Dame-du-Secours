import AVFoundation
import SwiftUI

@MainActor
private final class ParishCandleAudioPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var isPlaying = false
    private var player: AVAudioPlayer?
    private var continuation: CheckedContinuation<Void, Error>?

    func play(url: URL) async throws {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playback, mode: .spokenAudio)
                try session.setActive(true)
                let audio = try AVAudioPlayer(contentsOf: url)
                player = audio
                audio.delegate = self
                isPlaying = true
                if !audio.play() {
                    finish(error: ParishCandleError.playbackFailed)
                }
            } catch {
                finish(error: error)
            }
        }
    }

    func stop() {
        player?.stop()
        player = nil
        isPlaying = false
        let pending = continuation
        continuation = nil
        pending?.resume(throwing: CancellationError())
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        finish(error: flag ? nil : ParishCandleError.playbackFailed)
    }

    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        finish(error: error ?? ParishCandleError.playbackFailed)
    }

    private func finish(error: Error?) {
        player = nil
        isPlaying = false
        let pending = continuation
        continuation = nil
        if let error {
            pending?.resume(throwing: error)
        } else {
            pending?.resume()
        }
    }
}

private enum ParishCandleError: LocalizedError {
    case playbackFailed
    case audioMissing

    var errorDescription: String? {
        switch self {
        case .playbackFailed: return "A prayer recording could not be played. Please check the bundled audio files."
        case .audioMissing: return "The prayer audio files are missing from this iOS build."
        }
    }
}

struct ParishCandleView: View {
    let language: ParishLanguage
    @StateObject private var audio = ParishCandleAudioPlayer()
    @State private var currentIntention = -1
    @State private var completed = 0
    @State private var status = ""
    @State private var isLit = false
    @State private var prayerTask: Task<Void, Never>?

    private var lang: String { language.rawValue }

    private var intentions: [String] {
        switch language {
        case .arabic:
            return ["من أجل السلام", "من أجل الكنيسة", "من أجل العائلات", "من أجل الأطفال", "من أجل المرضى", "من أجل الموتى", "من أجل الخطأة", "من أجل المتعبين", "من أجل المضطهدين", "من أجل الفقراء والمحتاجين"]
        case .french:
            return ["Pour la paix", "Pour l’Église", "Pour les familles", "Pour les enfants", "Pour les malades", "Pour les défunts", "Pour les pécheurs", "Pour les personnes épuisées", "Pour les persécutés", "Pour les pauvres et les démunis"]
        case .italian:
            return ["Per la pace", "Per la Chiesa", "Per le famiglie", "Per i bambini", "Per i malati", "Per i defunti", "Per i peccatori", "Per gli affaticati", "Per i perseguitati", "Per i poveri e i bisognosi"]
        case .english:
            return ["For peace", "For the Church", "For families", "For children", "For the sick", "For the departed", "For sinners", "For the weary", "For the persecuted", "For the poor and needy"]
        }
    }

    private var prayerNames: [String] {
        switch language {
        case .arabic: return ["أبانا الذي", "السلام عليك يا مريم", "المجد للآب"]
        case .french: return ["Notre Père", "Je vous salue Marie", "Gloire au Père"]
        case .italian: return ["Padre Nostro", "Ave Maria", "Gloria al Padre"]
        case .english: return ["Our Father", "Hail Mary", "Glory Be"]
        }
    }

    private var words: [String: String] {
        switch language {
        case .arabic:
            return ["title":"أشعل شمعة","intro":"أشعل شمعة افتراضية كعلامة صلاة ورجاء. خذ لحظة صمت وصلِّ في قلبك.","start":"أشعل الشمعة وابدأ الصلوات","stop":"إيقاف الصلاة","ready":"خذ لحظة هدوء، ثم أشعل الشمعة لبدء الصلوات العشر.","praying":"الصلاة","complete":"اكتملت الصلوات العشر. انطفأت الشمعة، وليقبل الله نواياكم.","stopped":"تم إيقاف الصلاة.","progress":"التقدم"]
        case .french:
            return ["title":"Allumer un cierge","intro":"Allumez une bougie virtuelle comme signe de prière et d’espérance. Prenez un moment de silence et priez dans votre cœur.","start":"Allumer le cierge et commencer","stop":"Arrêter la prière","ready":"Prenez un moment de recueillement avant de commencer les dix intentions.","praying":"Prière","complete":"Les dix intentions ont été présentées. Le cierge s’est éteint. Que Dieu accueille vos intentions.","stopped":"La prière a été arrêtée.","progress":"Progression"]
        case .italian:
            return ["title":"Accendi una candela","intro":"Accendi una candela virtuale come segno di preghiera e speranza. Raccogliti un momento e prega nel cuore.","start":"Accendi la candela e inizia","stop":"Interrompi la preghiera","ready":"Raccogliti un momento prima di iniziare le dieci intenzioni.","praying":"Preghiera","complete":"Le dieci intenzioni sono state presentate. La candela si è spenta. Che Dio accolga le vostre intenzioni.","stopped":"La preghiera è stata interrotta.","progress":"Avanzamento"]
        case .english:
            return ["title":"Light a Candle","intro":"Light a virtual candle as a sign of prayer and hope. Take a quiet moment and pray in your heart.","start":"Light the candle and begin","stop":"Stop prayers","ready":"Take a quiet moment, then light the candle to begin the ten prayers.","praying":"Prayer","complete":"All ten prayer intentions are complete. The candle has gone out. May God receive your intentions.","stopped":"Prayer has been stopped.","progress":"Progress"]
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(words["intro"] ?? "")
                .font(.body)
                .foregroundStyle(ParishPalette.muted)
                .lineSpacing(5)

            VStack(spacing: 10) {
                Image(systemName: isLit ? "flame.fill" : "flame")
                    .font(.system(size: 66, weight: .light))
                    .foregroundStyle(isLit ? Color.orange : ParishPalette.gold)
                    .symbolEffect(.pulse, isActive: isLit)
                Text(isLit ? (intentions[safe: currentIntention] ?? "") : (words["ready"] ?? ""))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isLit ? ParishPalette.gold : ParishPalette.muted)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 22)
            .background(ParishPalette.card, in: RoundedRectangle(cornerRadius: 18))

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(words["progress"] ?? "Progress")
                    Spacer()
                    Text("\(completed)/10")
                        .monospacedDigit()
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(ParishPalette.muted)
                ProgressView(value: Double(completed), total: 10)
                    .tint(ParishPalette.gold)
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                ForEach(Array(intentions.enumerated()), id: \.offset) { index, intention in
                    HStack(spacing: 7) {
                        Image(systemName: index < completed ? "checkmark.circle.fill" : (index == currentIntention ? "circle.inset.filled" : "circle"))
                            .foregroundStyle(index < completed ? ParishPalette.gold : (index == currentIntention ? .orange : ParishPalette.muted))
                        Text(intention)
                            .font(.caption)
                            .foregroundStyle(.white)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(9)
                    .background(ParishPalette.card, in: RoundedRectangle(cornerRadius: 10))
                }
            }

            if !status.isEmpty {
                Text(status)
                    .font(.footnote)
                    .foregroundStyle(status == words["complete"] ? ParishPalette.gold : ParishPalette.muted)
            }

            Button {
                if prayerTask == nil { startPrayers() } else { stopPrayers() }
            } label: {
                HStack {
                    if audio.isPlaying { ProgressView().tint(ParishPalette.background) }
                    Text(prayerTask == nil ? (completed == 10 ? "↻ " + (language == .arabic ? "ابدأ من جديد" : language == .french ? "Recommencer" : language == .italian ? "Ricomincia" : "Start again") : (words["start"] ?? "")) : (words["stop"] ?? "Stop"))
                }
                .font(.subheadline.bold())
                .foregroundStyle(ParishPalette.background)
                .frame(maxWidth: .infinity)
                .padding(14)
                .background(ParishPalette.gold, in: RoundedRectangle(cornerRadius: 12))
            }
            .disabled(audio.isPlaying && prayerTask == nil)
        }
        .padding(.vertical, 8)
        .onDisappear { stopPrayers(updateStatus: false) }
        .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    private func audioURL(_ name: String) throws -> URL {
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav", subdirectory: "audio/\(lang)/rosary") else {
            throw ParishCandleError.audioMissing
        }
        return url
    }

    private func startPrayers() {
        prayerTask?.cancel()
        audio.stop()
        completed = 0
        currentIntention = -1
        isLit = true
        status = words["ready"] ?? ""
        prayerTask = Task {
            do {
                let files = ["our-father", "hail-mary", "glory-be"]
                for index in intentions.indices {
                    try Task.checkCancellation()
                    currentIntention = index
                    for (audioIndex, file) in files.enumerated() {
                        try Task.checkCancellation()
                        status = "\(words["praying"] ?? "Prayer") \(index + 1)/10 — \(prayerNames[audioIndex])"
                        try await audio.play(url: audioURL(file))
                    }
                    completed = index + 1
                }
                isLit = false
                status = words["complete"] ?? ""
                prayerTask = nil
            } catch is CancellationError {
                prayerTask = nil
            } catch {
                isLit = false
                status = error.localizedDescription
                prayerTask = nil
            }
        }
    }

    private func stopPrayers(updateStatus: Bool = true) {
        prayerTask?.cancel()
        prayerTask = nil
        audio.stop()
        isLit = false
        if updateStatus { status = words["stopped"] ?? "" }
    }
}

private extension Collection {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
