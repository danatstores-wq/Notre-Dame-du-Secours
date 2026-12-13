import AVKit
import Photos
import SwiftUI

@MainActor
final class ParishMediaDownloadModel: NSObject, ObservableObject, URLSessionDownloadDelegate {
    @Published var progress: Double = 0
    @Published var isDownloading = false
    @Published var downloadedFile: URL?
    @Published var statusMessage: String?
    private var session: URLSession?
    private var downloadLanguage: ParishLanguage = .english

    func download(_ url: URL, language: ParishLanguage) {
        guard url.scheme?.lowercased() == "https", !isDownloading else { return }
        downloadLanguage = language
        downloadedFile = nil
        statusMessage = nil
        progress = 0
        isDownloading = true
        session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
        session?.downloadTask(with: url).resume()
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                                didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                                totalBytesExpectedToWrite: Int64) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let fraction = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
        Task { @MainActor in progress = min(max(fraction, 0), 1) }
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                                didFinishDownloadingTo location: URL) {
        guard let response = downloadTask.response as? HTTPURLResponse,
              (200..<300).contains(response.statusCode),
              !["text/html", "application/json"].contains(response.mimeType?.lowercased() ?? "") else {
            Task { @MainActor in
                statusMessage = self.text(
                    "The media server returned an invalid response. Please try again.",
                    "أعاد خادم الوسائط استجابة غير صالحة. حاول مرة أخرى.",
                    "Le serveur multimédia a renvoyé une réponse invalide. Réessayez.",
                    "Il server multimediale ha restituito una risposta non valida. Riprova.",
                    downloadLanguage
                )
                isDownloading = false
                self.session?.invalidateAndCancel()
                self.session = nil
            }
            return
        }
        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: location.path)
            let fileSize = (attributes[.size] as? NSNumber)?.int64Value ?? 0
            guard fileSize > 0, fileSize <= 100 * 1024 * 1024 else {
                Task { @MainActor in
                    statusMessage = self.text(
                        "This file is empty or exceeds the 100 MB download limit.",
                        "الملف فارغ أو يتجاوز حد التنزيل البالغ 100 ميغابايت.",
                        "Ce fichier est vide ou dépasse la limite de téléchargement de 100 Mo.",
                        "Il file è vuoto o supera il limite di download di 100 MB.",
                        downloadLanguage
                    )
                    isDownloading = false
                    self.session?.invalidateAndCancel()
                    self.session = nil
                }
                return
            }
            let suffix = downloadTask.originalRequest?.url?.pathExtension
            let ext = suffix.flatMap { $0.isEmpty ? nil : $0 } ?? "media"
            let destination = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString).appendingPathExtension(ext)
            try FileManager.default.moveItem(at: location, to: destination)
            Task { @MainActor in
                downloadedFile = destination
                progress = 1
                isDownloading = false
                self.session?.invalidateAndCancel()
                self.session = nil
            }
        } catch {
            Task { @MainActor in
                statusMessage = error.localizedDescription
                isDownloading = false
                self.session?.invalidateAndCancel()
                self.session = nil
            }
        }
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error else { return }
        Task { @MainActor in
            statusMessage = error.localizedDescription
            isDownloading = false
            self.session?.invalidateAndCancel()
            self.session = nil
        }
    }

    func saveToPhotos(isVideo: Bool, language: ParishLanguage) {
        guard let file = downloadedFile else { return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                Task { @MainActor in self.statusMessage = self.text("Photo library access was not granted.", "لم يتم السماح بالوصول إلى مكتبة الصور.", "L’accès à la photothèque n’a pas été autorisé.", "L’accesso alla libreria foto non è stato autorizzato.", language) }
                return
            }
            PHPhotoLibrary.shared().performChanges {
                if isVideo { PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: file) }
                else { PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: file) }
            } completionHandler: { success, error in
                Task { @MainActor in
                    self.statusMessage = success
                        ? self.text("Saved to Photos.", "تم الحفظ في الصور.", "Enregistré dans Photos.", "Salvato in Foto.", language)
                        : (error?.localizedDescription ?? self.text("Could not save the file.", "تعذر حفظ الملف.", "Impossible d’enregistrer le fichier.", "Impossibile salvare il file.", language))
                }
            }
        }
    }

    private func text(_ en: String, _ ar: String, _ fr: String, _ it: String, _ language: ParishLanguage) -> String {
        switch language { case .arabic: return ar; case .french: return fr; case .italian: return it; case .english: return en }
    }
}

struct ParishMediaAssetView: View {
    let url: URL
    let isVideo: Bool
    let language: ParishLanguage
    @StateObject private var transfer = ParishMediaDownloadModel()
    private let gold = Color(red: 0.90, green: 0.80, blue: 0.60)

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if url.scheme?.lowercased() != "https" || url.host == nil {
                Text(label(
                    "This media link is not secure and cannot be opened.",
                    "رابط الوسائط هذا غير آمن ولا يمكن فتحه.",
                    "Ce lien multimédia n’est pas sécurisé et ne peut pas être ouvert.",
                    "Questo collegamento multimediale non è sicuro e non può essere aperto."
                ))
                .font(.footnote)
                .foregroundStyle(.secondary)
            } else if isVideo {
                VideoPlayer(player: AVPlayer(url: url))
                    .frame(height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                AsyncImage(url: url) { image in image.resizable().scaledToFit() }
                    placeholder: { ProgressView().tint(gold) }
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            HStack(spacing: 14) {
                Button { transfer.download(url, language: language) } label: {
                    Label(label("Download", "تنزيل", "Télécharger", "Scarica"), systemImage: "arrow.down.circle")
                }
                .disabled(transfer.isDownloading || url.scheme?.lowercased() != "https" || url.host == nil)
                .foregroundStyle(gold)

                if let file = transfer.downloadedFile {
                    ShareLink(item: file) {
                        Label(label("Share", "مشاركة", "Partager", "Condividi"), systemImage: "square.and.arrow.up")
                    }.foregroundStyle(gold)
                    Button { transfer.saveToPhotos(isVideo: isVideo, language: language) } label: {
                        Label(label("Save to Photos", "حفظ في الصور", "Enregistrer dans Photos", "Salva in Foto"), systemImage: "photo")
                    }.foregroundStyle(gold)
                }
            }
            if transfer.isDownloading {
                ProgressView(value: transfer.progress).tint(gold)
                Text("\(Int(transfer.progress * 100))%").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            if let message = transfer.statusMessage {
                Text(message).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func label(_ en: String, _ ar: String, _ fr: String, _ it: String) -> String {
        switch language { case .arabic: return ar; case .french: return fr; case .italian: return it; case .english: return en }
    }
}
