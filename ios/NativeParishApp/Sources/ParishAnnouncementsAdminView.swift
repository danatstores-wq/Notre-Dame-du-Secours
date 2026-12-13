import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

struct ParishAnnouncementsAdminView: View {
    let language: ParishLanguage
    @EnvironmentObject private var backend: ParishBackend
    @State private var payload: [String: Any] = [:]
    @State private var announcements: [[String: Any]] = []
    @State private var isLoading = false
    @State private var isSaving = false
    @State private var loaded = false
    @State private var status = ""
    @State private var recorder: AVAudioRecorder?
    @State private var recordingURL: URL?
    @State private var recordingIndex: Int?
    @State private var uploadingIndex: Int?
    @State private var showAudioImporter = false
    @State private var audioImportIndex: Int?
    @State private var showPDFImporter = false
    @State private var pdfImportIndex: Int?
    @State private var editingLanguage = "EN"

    private var words: [String: String] {
        switch language {
        case .arabic:
            return ["title":"إدارة إعلانات الكاهن","hint":"أضف الإعلان وحدد تاريخ نشره وانتهائه، وأدخل العنوان والنص باللغات الأربع.","add":"إضافة إعلان","date":"تاريخ الإعلان","expiry":"تاريخ انتهاء الإعلان","hasExpiry":"تحديد تاريخ انتهاء","titleField":"العنوان","body":"نص الإعلان","ar":"العربية","fr":"الفرنسية","it":"الإيطالية","en":"الإنجليزية","voice":"الملاحظة الصوتية الحالية","voicePreserved":"سيتم الاحتفاظ بالملاحظة الصوتية الحالية.","record":"تسجيل ملاحظة صوتية","stopUpload":"إيقاف التسجيل ورفعه","chooseAudio":"اختيار ملف صوتي","attachPDF":"إرفاق ملف PDF","uploadingPDF":"جارٍ رفع ملف PDF…","uploadedPDF":"تم رفع ملف PDF. احفظ التغييرات لنشره.","uploadingAudio":"جارٍ رفع الملف الصوتي…","uploadedAudio":"تم رفع الملاحظة الصوتية. احفظ التغييرات لنشرها.","microphonePermission":"يجب السماح باستخدام الميكروفون لتسجيل الملاحظة الصوتية.","remove":"حذف الإعلان","save":"حفظ ونشر التغييرات","loading":"جارٍ تحميل الإعلانات…","saved":"تم حفظ الإعلانات.","empty":"لا توجد إعلانات بعد.","error":"تعذّر تحميل الإعلانات."]
        case .french:
            return ["title":"Gérer les annonces du curé","hint":"Ajoutez une annonce, définissez ses dates de publication et d’expiration, puis saisissez le titre et le texte dans les quatre langues.","add":"Ajouter une annonce","date":"Date de l’annonce","expiry":"Date d’expiration","hasExpiry":"Définir une date d’expiration","titleField":"Titre","body":"Texte de l’annonce","ar":"Arabe","fr":"Français","it":"Italien","en":"Anglais","voice":"Note vocale actuelle","voicePreserved":"La note vocale actuelle sera conservée.","record":"Enregistrer une note vocale","stopUpload":"Arrêter et téléverser","chooseAudio":"Choisir un fichier audio","attachPDF":"Joindre un fichier PDF","uploadingPDF":"Téléversement du PDF…","uploadedPDF":"PDF téléversé. Enregistrez les modifications pour le publier.","uploadingAudio":"Téléversement du fichier audio…","uploadedAudio":"Note vocale téléversée. Enregistrez les modifications pour la publier.","microphonePermission":"L’accès au microphone est nécessaire pour enregistrer une note vocale.","remove":"Supprimer l’annonce","save":"Enregistrer et publier","loading":"Chargement des annonces…","saved":"Annonces enregistrées.","empty":"Aucune annonce pour le moment.","error":"Impossible de charger les annonces."]
        case .italian:
            return ["title":"Gestisci gli avvisi del parroco","hint":"Aggiungi un avviso, imposta le date di pubblicazione e scadenza e inserisci titolo e testo nelle quattro lingue.","add":"Aggiungi avviso","date":"Data dell’avviso","expiry":"Data di scadenza","hasExpiry":"Imposta una data di scadenza","titleField":"Titolo","body":"Testo dell’avviso","ar":"Arabo","fr":"Francese","it":"Italiano","en":"Inglese","voice":"Nota vocale attuale","voicePreserved":"La nota vocale attuale sarà conservata.","record":"Registra una nota vocale","stopUpload":"Ferma e carica","chooseAudio":"Scegli un file audio","attachPDF":"Allega file PDF","uploadingPDF":"Caricamento PDF…","uploadedPDF":"PDF caricato. Salva le modifiche per pubblicarlo.","uploadingAudio":"Caricamento del file audio…","uploadedAudio":"Nota vocale caricata. Salva le modifiche per pubblicarla.","microphonePermission":"È necessario consentire l’accesso al microfono per registrare una nota vocale.","remove":"Elimina avviso","save":"Salva e pubblica le modifiche","loading":"Caricamento degli avvisi…","saved":"Avvisi salvati.","empty":"Nessun avviso al momento.","error":"Impossibile caricare gli avvisi."]
        case .english:
            return ["title":"Manage Priest Announcements","hint":"Add an announcement, set its publication and expiry dates, and enter its title and text in all four languages.","add":"Add announcement","date":"Announcement date","expiry":"Announcement expiry date","hasExpiry":"Set an expiry date","titleField":"Title","body":"Announcement text","ar":"Arabic","fr":"French","it":"Italian","en":"English","voice":"Existing voice note","voicePreserved":"The existing voice note will be preserved.","record":"Record voice note","stopUpload":"Stop and upload","chooseAudio":"Choose audio file","attachPDF":"Attach PDF file","uploadingPDF":"Uploading PDF…","uploadedPDF":"PDF uploaded. Save changes to publish it.","uploadingAudio":"Uploading audio file…","uploadedAudio":"Voice note uploaded. Save changes to publish it.","microphonePermission":"Microphone permission is required to record a voice note.","remove":"Delete announcement","save":"Save and publish changes","loading":"Loading announcements…","saved":"Announcements saved.","empty":"There are no announcements yet.","error":"Could not load announcements."]
        }
    }
    var body: some View {
        Form {
            Section {
                Text(words["hint"] ?? "")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button {
                    addAnnouncement()
                } label: {
                    Label(words["add"] ?? "", systemImage: "plus.circle.fill")
                }
            }

            if isLoading {
                Section { ProgressView(words["loading"] ?? "").tint(ParishPalette.gold) }
            } else if announcements.isEmpty {
                Section { Text(words["empty"] ?? "").foregroundStyle(.secondary) }
            } else {
                ForEach(announcements.indices, id: \.self) { index in
                    announcementSection(index)
                }
            }

            if !status.isEmpty {
                Section {
                    Text(status)
                        .font(.footnote)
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
        .fileImporter(isPresented: $showAudioImporter, allowedContentTypes: [.audio], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls):
                guard let index = audioImportIndex else { return }
                Task { await uploadAudioFiles(urls, for: index) }
            case .failure(let error):
                status = error.localizedDescription
            }
        }
        .fileImporter(isPresented: $showPDFImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let index = pdfImportIndex, let url = urls.first else { return }
                Task { await uploadPDF(url, for: index) }
            case .failure(let error):
                status = error.localizedDescription
            }
        }
        .onDisappear {
            recorder?.stop()
            recorder = nil
            if let recordingURL { try? FileManager.default.removeItem(at: recordingURL) }
            recordingURL = nil
            recordingIndex = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    @ViewBuilder
    private func announcementSection(_ index: Int) -> some View {
        Section {
            DatePicker(words["date"] ?? "", selection: dateBinding(index: index, key: "date"), displayedComponents: .date)
            Toggle(words["hasExpiry"] ?? "", isOn: expiryEnabledBinding(index: index))
            if (announcements[index]["expiresOn"] as? String) != nil {
                DatePicker(words["expiry"] ?? "", selection: dateBinding(index: index, key: "expiresOn"), displayedComponents: .date)
            }

            Picker("Language", selection: $editingLanguage) {
                Text(words["ar"] ?? "Arabic").tag("AR")
                Text(words["en"] ?? "English").tag("EN")
                Text(words["fr"] ?? "French").tag("FR")
                Text(words["it"] ?? "Italian").tag("IT")
            }
            languageEditor(index: index, code: editingLanguage)

            ForEach(Array((announcements[index]["voiceNotes"] as? [[String: Any]] ?? ((announcements[index]["voiceNote"] as? [String: Any]).map { [$0] } ?? [])).enumerated()), id: \.offset) { entry in
                if let rawURL = entry.element["url"] as? String, let url = URL(string: rawURL) {
                    Link(rawURL, destination: url).font(.footnote).lineLimit(2)
                }
            }
            if announcements[index]["voiceNotes"] != nil {
                Text(words["voicePreserved"] ?? "").font(.caption2).foregroundStyle(.secondary)
            }

            HStack {
                Button {
                    if recordingIndex == index {
                        stopAndUploadRecording()
                    } else {
                        Task { await startRecording(for: index) }
                    }
                } label: {
                    Label(recordingIndex == index ? (words["stopUpload"] ?? "Stop and upload") : (words["record"] ?? "Record voice note"),
                          systemImage: recordingIndex == index ? "stop.circle.fill" : "mic.circle.fill")
                }
                .disabled(uploadingIndex != nil || (recordingIndex != nil && recordingIndex != index))
                Button {
                    audioImportIndex = index
                    showAudioImporter = true
                } label: {
                    Label(words["chooseAudio"] ?? "Choose audio file", systemImage: "waveform")
                }
                .disabled(uploadingIndex != nil || recordingIndex != nil)
            }
            let documents = announcements[index]["documents"] as? [[String: Any]] ?? []
            ForEach(Array(documents.enumerated()), id: \.offset) { _, document in
                if let rawURL = document["url"] as? String,
                   let url = URL(string: rawURL), url.scheme?.lowercased() == "https" {
                    Link(destination: url) {
                        Label(document["name"] as? String ?? "PDF", systemImage: "doc.text")
                    }
                    .font(.footnote)
                }
            }
            Button {
                pdfImportIndex = index
                showPDFImporter = true
            } label: {
                Label(words["attachPDF"] ?? "Attach PDF file", systemImage: "doc.badge.plus")
            }
            .disabled(uploadingIndex != nil || recordingIndex != nil)
            if uploadingIndex == index {
                ProgressView(words["uploadingPDF"] ?? "Uploading PDF…")
            }

            Button(role: .destructive) {
                announcements.remove(at: index)
                status = ""
            } label: {
                Label(words["remove"] ?? "", systemImage: "trash")
            }
        } header: {
            Text((announcements[index]["title" + language.rawValue.uppercased()] as? String)
                .flatMap { $0.isEmpty ? nil : $0 } ?? "\(words["add"] ?? "") #\(index + 1)")
        }
    }

    private func languageEditor(index: Int, code: String) -> some View {
        let label = words[code.lowercased()] ?? code
        return Group {
            TextField("\(words["titleField"] ?? "") — \(label)", text: stringBinding(index: index, key: "title\(code)"))
            VStack(alignment: .leading, spacing: 5) {
                Text("\(words["body"] ?? "") — \(label)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextEditor(text: stringBinding(index: index, key: "body\(code)"))
                    .frame(minHeight: 90)
            }
        }
    }

    private func stringBinding(index: Int, key: String) -> Binding<String> {
        Binding(
            get: { announcements.indices.contains(index) ? announcements[index][key] as? String ?? "" : "" },
            set: { value in
                guard announcements.indices.contains(index) else { return }
                announcements[index][key] = value
                status = ""
            }
        )
    }

    private func expiryEnabledBinding(index: Int) -> Binding<Bool> {
        Binding(
            get: {
                guard announcements.indices.contains(index),
                      let value = announcements[index]["expiresOn"] as? String else { return false }
                return !value.isEmpty
            },
            set: { enabled in
                guard announcements.indices.contains(index) else { return }
                if enabled {
                    announcements[index]["expiresOn"] = announcements[index]["date"] as? String ?? dateString(Date())
                } else {
                    announcements[index].removeValue(forKey: "expiresOn")
                }
                status = ""
            }
        )
    }

    private func dateBinding(index: Int, key: String) -> Binding<Date> {
        Binding(
            get: {
                guard announcements.indices.contains(index),
                      let value = announcements[index][key] as? String,
                      let date = parseDate(value) else { return Date() }
                return date
            },
            set: { date in
                guard announcements.indices.contains(index) else { return }
                announcements[index][key] = dateString(date)
                status = ""
            }
        )
    }

    private func dateString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private func parseDate(_ value: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: String(value.prefix(10)))
    }

    private func startRecording(for index: Int) async {
        guard backend.isPriest, recordingIndex == nil, uploadingIndex == nil else { return }
        let session = AVAudioSession.sharedInstance()
        let granted = await withCheckedContinuation { continuation in
            session.requestRecordPermission { allowed in continuation.resume(returning: allowed) }
        }
        guard granted else {
            status = words["microphonePermission"] ?? "Microphone permission is required."
            return
        }
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("parish-announcement-\(UUID().uuidString).m4a")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]
            let newRecorder = try AVAudioRecorder(url: url, settings: settings)
            guard newRecorder.record() else {
                throw NSError(domain: "ParishAudioRecorder", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not start audio recording."])
            }
            recorder = newRecorder
            recordingURL = url
            recordingIndex = index
            status = ""
        } catch {
            status = error.localizedDescription
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func stopAndUploadRecording() {
        guard let activeRecorder = recorder,
              let url = recordingURL,
              let index = recordingIndex else { return }
        activeRecorder.stop()
        recorder = nil
        recordingURL = nil
        recordingIndex = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        Task { await uploadAudio(fileURL: url, for: index) }
    }

    @MainActor
    private func uploadAudioFiles(_ urls: [URL], for index: Int) async {
        guard backend.isPriest, announcements.indices.contains(index) else { return }
        var uploadedCount = 0
        for source in urls {
            let hasAccess = source.startAccessingSecurityScopedResource()
            defer { if hasAccess { source.stopAccessingSecurityScopedResource() } }
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent("parish-audio-\(UUID().uuidString).\(source.pathExtension.isEmpty ? "m4a" : source.pathExtension)")
            do {
                try FileManager.default.copyItem(at: source, to: copy)
                await uploadAudio(fileURL: copy, for: index)
                if status == (words["uploadedAudio"] ?? "Voice note uploaded.") { uploadedCount += 1 }
            } catch { status = error.localizedDescription; break }
        }
        if uploadedCount > 1 { status = "Uploaded \(uploadedCount) audio files. Save changes to publish them." }
    }

    @MainActor
    private func uploadAudio(fileURL: URL, for index: Int) async {
        guard backend.isPriest, announcements.indices.contains(index) else { return }
        uploadingIndex = index
        status = words["uploadingAudio"] ?? "Uploading audio…"
        defer {
            uploadingIndex = nil
            try? FileManager.default.removeItem(at: fileURL)
        }
        do {
            let expiry = announcements[index]["expiresOn"] as? String ?? ""
            let uploaded = try await ParishMediaUploader.uploadAnnouncementAudio(fileURL: fileURL, expiryDate: expiry)
            guard announcements.indices.contains(index) else { return }
            var voiceNotes = announcements[index]["voiceNotes"] as? [[String: Any]] ?? []
            if let legacy = announcements[index]["voiceNote"] as? [String: Any], voiceNotes.isEmpty { voiceNotes.append(legacy) }
            voiceNotes.append(uploaded)
            announcements[index]["voiceNotes"] = voiceNotes
            announcements[index]["voiceNote"] = uploaded
            status = words["uploadedAudio"] ?? "Voice note uploaded."
        } catch {
            status = error.localizedDescription
        }
    }

    @MainActor
    private func uploadPDF(_ sourceURL: URL, for index: Int) async {
        guard backend.isPriest, announcements.indices.contains(index) else { return }
        let hasAccess = sourceURL.startAccessingSecurityScopedResource()
        defer { if hasAccess { sourceURL.stopAccessingSecurityScopedResource() } }
        uploadingIndex = index
        status = words["uploadingPDF"] ?? "Uploading PDF…"
        defer { uploadingIndex = nil }
        do {
            let expiry = announcements[index]["expiresOn"] as? String ?? ""
            let uploaded = try await ParishMediaUploader.uploadAnnouncementPDF(fileURL: sourceURL, expiryDate: expiry)
            guard announcements.indices.contains(index) else { return }
            var documents = announcements[index]["documents"] as? [[String: Any]] ?? []
            documents.append(uploaded)
            announcements[index]["documents"] = documents
            status = words["uploadedPDF"] ?? "PDF uploaded. Save changes to publish it."
        } catch {
            status = error.localizedDescription
        }
    }

    private func addAnnouncement() {
        announcements.append([
            "id": "announcement-\(UUID().uuidString)",
            "date": dateString(Date()),
            "titleAR": "", "titleEN": "", "titleFR": "", "titleIT": "",
            "bodyAR": "", "bodyEN": "", "bodyFR": "", "bodyIT": ""
        ])
        status = ""
    }

    @MainActor
    private func load() async {
        guard backend.isPriest else {
            status = "Priest access required."
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            var raw = try await backend.loadSiteContent(key: "announcements")
            if raw == nil, let url = Bundle.main.url(forResource: "announcements", withExtension: "json") {
                raw = try String(contentsOf: url, encoding: .utf8)
            }
            guard let raw, let data = raw.data(using: .utf8),
                  let decoded = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw ParishBackendError.invalidSiteContent
            }
            payload = decoded
            announcements = decoded["announcements"] as? [[String: Any]] ?? []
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
            payload["announcements"] = announcements
            let data = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
            guard let json = String(data: data, encoding: .utf8) else {
                throw ParishBackendError.invalidSiteContent
            }
            let notificationResult = try await backend.saveSiteContent(key: "announcements", json: json)
            status = notificationResult.message(savedMessage: words["saved"] ?? "Saved.", language: language)
        } catch {
            status = error.localizedDescription
        }
    }
}
