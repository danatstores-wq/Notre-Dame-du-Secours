import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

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
    @State private var showMediaImporter = false
    @State private var mediaImportTarget: ParishLifeImportTarget = .images
    @State private var pendingItemID: String?
    @State private var uploadingMedia = false
    @State private var recorder: AVAudioRecorder?
    @State private var recordingURL: URL?
    @State private var recordingItemID: String?
    @State private var uploadingVoice = false
    @State private var editingLanguage = "en"

    private let keys = ["groups", "activities", "galleries", "videos"]
    private var key: String { keys[tab] }
    private var words: [String: String] {
        switch language {
        case .arabic: return ["title":"إدارة حياة الرعية","groups":"المجموعات","activities":"النشاطات","galleries":"معرض الصور","videos":"الفيديوهات","add":"إضافة عنصر","name":"العنوان","description":"الوصف","date":"التاريخ","image":"رابط الصورة","video":"رابط الفيديو","voice":"رابط الملاحظة الصوتية","save":"حفظ التغييرات","delete":"حذف","loading":"جارٍ التحميل…","saved":"تم حفظ المحتوى.","empty":"لا توجد عناصر في هذا القسم.","hint":"اختر الصور والفيديوهات والتسجيلات لرفعها عبر خدمة الوسائط الحالية.","uploadImages":"رفع الصور","uploadVideo":"رفع فيديو","uploadVoice":"رفع ملاحظة صوتية","uploadPDF":"إرفاق ملف PDF","recordVoice":"تسجيل ملاحظة صوتية","stopUploadVoice":"إيقاف التسجيل ورفعه","microphonePermission":"يجب السماح باستخدام الميكروفون لتسجيل الملاحظة الصوتية.","uploading":"جارٍ رفع الوسائط…","uploaded":"تم رفع الوسائط بنجاح."]
        case .french: return ["title":"Gérer la vie paroissiale","groups":"Groupes","activities":"Activités","galleries":"Galeries photos","videos":"Vidéos","add":"Ajouter un élément","name":"Titre","description":"Description","date":"Date","image":"URL de l’image","video":"URL de la vidéo","voice":"URL du message vocal","save":"Enregistrer","delete":"Supprimer","loading":"Chargement…","saved":"Contenu enregistré.","empty":"Aucun élément dans cette rubrique.","hint":"Sélectionnez des photos, vidéos ou notes vocales à téléverser.","uploadImages":"Téléverser des photos","uploadVideo":"Téléverser une vidéo","uploadVoice":"Téléverser une note vocale","uploadPDF":"Joindre un fichier PDF","recordVoice":"Enregistrer une note vocale","stopUploadVoice":"Arrêter et téléverser","microphonePermission":"L’accès au microphone est nécessaire pour enregistrer une note vocale.","uploading":"Téléversement des médias…","uploaded":"Médias téléversés."]
        case .italian: return ["title":"Gestisci la vita parrocchiale","groups":"Gruppi","activities":"Attività","galleries":"Gallerie fotografiche","videos":"Video","add":"Aggiungi elemento","name":"Titolo","description":"Descrizione","date":"Data","image":"URL immagine","video":"URL video","voice":"URL messaggio vocale","save":"Salva modifiche","delete":"Elimina","loading":"Caricamento…","saved":"Contenuto salvato.","empty":"Nessun elemento in questa sezione.","hint":"Seleziona foto, video o note vocali da caricare.","uploadImages":"Carica foto","uploadVideo":"Carica video","uploadVoice":"Carica nota vocale","uploadPDF":"Allega file PDF","recordVoice":"Registra una nota vocale","stopUploadVoice":"Ferma e carica","microphonePermission":"È necessario consentire l’accesso al microfono per registrare una nota vocale.","uploading":"Caricamento media…","uploaded":"Media caricati."]
        case .english: return ["title":"Manage Parish Life","groups":"Groups","activities":"Activities","galleries":"Photo Galleries","videos":"Videos","add":"Add item","name":"Title","description":"Description","date":"Date","image":"Image URL","video":"Video URL","voice":"Voice note URL","save":"Save changes","delete":"Delete","loading":"Loading…","saved":"Parish Life content saved.","empty":"No items in this section.","hint":"Choose photos, videos, or voice notes to upload through the existing media service.","uploadImages":"Upload photos","uploadVideo":"Upload video","uploadVoice":"Upload voice note","uploadPDF":"Attach PDF","recordVoice":"Record voice note","stopUploadVoice":"Stop and upload","microphonePermission":"Microphone permission is required to record a voice note.","uploading":"Uploading media…","uploaded":"Media uploaded successfully."]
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
                        Picker("Language", selection: $editingLanguage) {
                            Text("العربية").tag("ar")
                            Text("Français").tag("fr")
                            Text("Italiano").tag("it")
                            Text("English").tag("en")
                        }
                        TextField(words["name"] ?? "Title", text: localizedField(index, parent: "title", language: editingLanguage))
                        VStack(alignment: .leading) {
                            Text(words["description"] ?? "Description").font(.caption).foregroundStyle(.secondary)
                            TextEditor(text: localizedField(index, parent: "description", language: editingLanguage)).frame(minHeight: 65)
                        }
                        if tab == 1 { TextField(words["date"] ?? "Date", text: field(index, "date")) }
                        if tab != 3 {
                            Button { beginMediaImport(.images, item: items[index]) } label: {
                                Label(words["uploadImages"] ?? "Upload photos", systemImage: "photo.on.rectangle.angled")
                            }.disabled(uploadingMedia)
                            TextField(words["image"] ?? "Image URL", text: field(index, "image"))
                            if tab == 2 {
                                TextField(words["image"] ?? "Image URL", text: field(index, "image2"))
                            }
                            Button { beginMediaImport(.audio, item: items[index]) } label: {
                                Label(words["uploadVoice"] ?? "Upload voice note", systemImage: "waveform")
                            }.disabled(uploadingMedia)
                            Button {
                                if recordingItemID == items[index]["id"] as? String {
                                    stopAndUploadVoiceRecording()
                                } else {
                                    Task { await startVoiceRecording(for: items[index]) }
                                }
                            } label: {
                                Label(recordingItemID == items[index]["id"] as? String ? (words["stopUploadVoice"] ?? "Stop and upload") : (words["recordVoice"] ?? "Record voice note"),
                                      systemImage: recordingItemID == items[index]["id"] as? String ? "stop.circle.fill" : "mic.circle.fill")
                            }
                            .disabled(uploadingVoice || uploadingMedia || (recordingItemID != nil && recordingItemID != items[index]["id"] as? String))
                            TextField(words["voice"] ?? "Voice URL", text: field(index, "voiceURL"))
                        }
                        if tab == 3 {
                            Button { beginMediaImport(.video, item: items[index]) } label: {
                                Label(words["uploadVideo"] ?? "Upload video", systemImage: "video")
                            }.disabled(uploadingMedia)
                            TextField(words["video"] ?? "Video URL", text: field(index, "videoURL"))
                        }
                        Button { beginMediaImport(.pdf, item: items[index]) } label: {
                            Label(words["uploadPDF"] ?? "Attach PDF", systemImage: "doc.badge.plus")
                        }.disabled(uploadingMedia)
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
        .onDisappear { cancelVoiceRecording() }
        .fileImporter(isPresented: $showMediaImporter,
                      allowedContentTypes: mediaImportTarget.allowedTypes,
                      allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls):
                Task { await uploadSelectedMedia(urls) }
            case .failure(let error):
                status = error.localizedDescription
            }
        }
        .onChange(of: tab) { _ in status = "" }
        .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    private func beginMediaImport(_ target: ParishLifeImportTarget, item: [String: Any]) {
        mediaImportTarget = target
        pendingItemID = item["id"] as? String
        showMediaImporter = true
    }

    @MainActor private func uploadSelectedMedia(_ urls: [URL]) async {
        guard backend.isPriest else { status = "Priest access required."; return }
        guard let itemID = pendingItemID,
              items.contains(where: { ($0["id"] as? String) == itemID }) else {
            status = "Select a Parish Life item first."
            return
        }
        if mediaImportTarget == .images && urls.count > 30 {
            status = "Select no more than 30 photos at a time."
            return
        }
        uploadingMedia = true
        defer { uploadingMedia = false }
        status = words["uploading"] ?? "Uploading media…"
        var successful = 0
        do {
            for url in urls {
                let hasAccess = url.startAccessingSecurityScopedResource()
                defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
                let uploadSection = mediaImportTarget == .pdf ? "parish-life" : "parish"
                let contentDate = mediaImportTarget == .pdf ? (items.first(where: { ($0["id"] as? String) == itemID })?["date"] as? String) : nil
                let metadata = try await ParishMediaUploader.uploadParishMedia(fileURL: url, kind: mediaImportTarget.uploadKind, section: uploadSection, contentDate: contentDate)
                guard let currentIndex = items.firstIndex(where: { ($0["id"] as? String) == itemID }) else {
                    throw ParishBackendError.invalidSiteContent
                }
                switch mediaImportTarget {
                case .images:
                    var images = items[currentIndex]["images"] as? [[String: Any]] ?? []
                    images.append(metadata)
                    items[currentIndex]["images"] = images
                    if let firstURL = images.first?["url"] as? String {
                        items[currentIndex]["image"] = firstURL
                        items[currentIndex]["photo"] = firstURL
                    }
                case .video:
                    if successful == 0 {
                        items[currentIndex]["video"] = metadata
                        items[currentIndex]["videoURL"] = metadata["url"] as? String ?? ""
                    } else {
                        var newItem: [String: Any] = ["id":"parish-videos-\(UUID().uuidString)", "title":["ar":url.deletingPathExtension().lastPathComponent,"fr":url.deletingPathExtension().lastPathComponent,"it":url.deletingPathExtension().lastPathComponent,"en":url.deletingPathExtension().lastPathComponent], "description":["ar":"","fr":"","it":"","en":""], "video":metadata, "videoURL":metadata["url"] as? String ?? ""]
                        items.append(newItem)
                    }
                case .pdf:
                    var documents = items[currentIndex]["documents"] as? [[String: Any]] ?? []
                    documents.append(metadata)
                    items[currentIndex]["documents"] = documents
                case .audio:
                    var voiceNotes = items[currentIndex]["voiceNotes"] as? [[String: Any]] ?? []
                    if let legacy = items[currentIndex]["voiceNote"] as? [String: Any], voiceNotes.isEmpty { voiceNotes.append(legacy) }
                    voiceNotes.append(metadata)
                    items[currentIndex]["voiceNotes"] = voiceNotes
                    items[currentIndex]["voiceNote"] = metadata
                    items[currentIndex]["voiceURL"] = metadata["url"] as? String ?? ""
                }
                successful += 1
            }
            status = successful == urls.count ? (words["uploaded"] ?? "Media uploaded.") : "Uploaded \(successful) of \(urls.count) files."
        } catch {
            status = successful > 0 ? "Uploaded \(successful) file(s). \(error.localizedDescription)" : error.localizedDescription
        }
    }

    private func startVoiceRecording(for item: [String: Any]) async {
        guard backend.isPriest, recordingItemID == nil, !uploadingVoice, !uploadingMedia,
              let itemID = item["id"] as? String else { return }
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
                .appendingPathComponent("parish-life-voice-\\(UUID().uuidString).m4a")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]
            let newRecorder = try AVAudioRecorder(url: url, settings: settings)
            guard newRecorder.record() else {
                throw NSError(domain: "ParishAudioRecorder", code: 1,
                              userInfo: [NSLocalizedDescriptionKey: "Could not start audio recording."])
            }
            recorder = newRecorder
            recordingURL = url
            recordingItemID = itemID
            status = ""
        } catch {
            status = error.localizedDescription
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func stopAndUploadVoiceRecording() {
        guard let activeRecorder = recorder, let url = recordingURL, let itemID = recordingItemID else { return }
        activeRecorder.stop()
        recorder = nil
        recordingURL = nil
        recordingItemID = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        Task { await uploadVoiceRecording(fileURL: url, itemID: itemID) }
    }

    private func cancelVoiceRecording() {
        recorder?.stop()
        recorder = nil
        recordingItemID = nil
        if let recordingURL { try? FileManager.default.removeItem(at: recordingURL) }
        recordingURL = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    @MainActor private func uploadVoiceRecording(fileURL: URL, itemID: String) async {
        guard backend.isPriest, let index = items.firstIndex(where: { ($0["id"] as? String) == itemID }) else {
            try? FileManager.default.removeItem(at: fileURL)
            return
        }
        uploadingVoice = true
        status = words["uploading"] ?? "Uploading media…"
        defer {
            uploadingVoice = false
            try? FileManager.default.removeItem(at: fileURL)
        }
        do {
            let metadata = try await ParishMediaUploader.uploadParishMedia(fileURL: fileURL, kind: .audio)
            guard let currentIndex = items.firstIndex(where: { ($0["id"] as? String) == itemID }) else {
                throw ParishBackendError.invalidSiteContent
            }
            var voiceNotes = items[currentIndex]["voiceNotes"] as? [[String: Any]] ?? []
            if let legacy = items[currentIndex]["voiceNote"] as? [String: Any], voiceNotes.isEmpty { voiceNotes.append(legacy) }
            voiceNotes.append(metadata)
            items[currentIndex]["voiceNotes"] = voiceNotes
            items[currentIndex]["voiceNote"] = metadata
            items[currentIndex]["voiceURL"] = metadata["url"] as? String ?? ""
            status = words["uploaded"] ?? "Media uploaded successfully."
        } catch {
            status = error.localizedDescription
        }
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
            let notificationResult = try await backend.saveSiteContent(key: "parishLife", json: json)
            status = notificationResult.message(savedMessage: words["saved"] ?? "Saved.", language: language)
        } catch { status = error.localizedDescription }
    }
}

private extension Collection {
    subscript(safe index: Index) -> Element? { indices.contains(index) ? self[index] : nil }
}


private enum ParishLifeImportTarget: Equatable {
    case images
    case video
    case audio
    case pdf

    var allowedTypes: [UTType] {
        switch self {
        case .images: return [.image]
        case .video: return [.movie, .video]
        case .audio: return [.audio]
        case .pdf: return [.pdf]
        }
    }

    var uploadKind: ParishMediaKind {
        switch self {
        case .images: return .image
        case .video: return .video
        case .audio: return .audio
        case .pdf: return .pdf
        }
    }
}
