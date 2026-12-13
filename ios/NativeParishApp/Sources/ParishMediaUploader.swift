import Foundation
import FirebaseAuth

enum ParishMediaKind: Equatable {
    case image
    case video
    case audio
    case pdf

    var maximumBytes: Int {
        switch self {
        case .image: return 8 * 1024 * 1024
        case .video: return 100 * 1024 * 1024
        case .audio: return 100 * 1024 * 1024
        case .pdf: return 25 * 1024 * 1024
        }
    }

    var label: String {
        switch self {
        case .image: return "image"
        case .video: return "video"
        case .audio: return "audio"
        case .pdf: return "pdf"
        }
    }
}

enum ParishMediaUploader {
    private static let mediaAPI = URL(string: "https://notre-dame-media-api-r2-migration.notredamedusecours5.workers.dev/upload")!

    static func uploadAnnouncementAudio(fileURL: URL, expiryDate: String) async throws -> [String: Any] {
        try await upload(fileURL: fileURL, kind: .audio, section: "announcements", expiryDate: expiryDate)
    }

    static func uploadAnnouncementPDF(fileURL: URL, expiryDate: String) async throws -> [String: Any] {
        try await upload(fileURL: fileURL, kind: .pdf, section: "announcements", expiryDate: expiryDate)
    }

    static func uploadParishMedia(fileURL: URL, kind: ParishMediaKind, section: String = "parish", contentDate: String? = nil) async throws -> [String: Any] {
        try await upload(fileURL: fileURL, kind: kind, section: section, expiryDate: contentDate)
    }

    private static func upload(fileURL: URL, kind: ParishMediaKind, section: String, expiryDate: String?) async throws -> [String: Any] {
        guard let user = Auth.auth().currentUser else { throw ParishBackendError.signInRequired }
        try await user.reload()
        guard ParishAccess.isVerifiedPriest(email: user.email, emailVerified: user.isEmailVerified) else {
            throw ParishBackendError.priestAccessRequired
        }
        let attributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        let fileSize = (attributes[.size] as? NSNumber)?.intValue ?? 0
        guard fileSize > 0, fileSize <= kind.maximumBytes else {
            throw ParishMediaUploadError.invalidFileSize(kind.label, kind.maximumBytes)
        }
        let mimeType = mimeTypeFor(fileURL, kind: kind)
        guard mimeType != "application/octet-stream" else { throw ParishMediaUploadError.unsupportedFileType(kind.label) }

        let idToken = try await user.getIDToken(forcingRefresh: true)
        let safeName = fileURL.lastPathComponent.unicodeScalars.map { scalar -> Character in
            CharacterSet.alphanumerics.contains(scalar) || "._-".unicodeScalars.contains(scalar) ? Character(scalar) : "_"
        }
        let uploadName = "\(Int(Date().timeIntervalSince1970 * 1000))-\(String(safeName))"
        let boundary = "ParishR2-\(UUID().uuidString)"
        let bodyURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("parish-media-upload-\(UUID().uuidString).multipart")
        guard FileManager.default.createFile(atPath: bodyURL.path, contents: nil) else {
            throw ParishMediaUploadError.temporaryFileCreationFailed
        }
        defer { try? FileManager.default.removeItem(at: bodyURL) }

        let output = try FileHandle(forWritingTo: bodyURL)
        defer { try? output.close() }
        try appendField("kind", kind.label, boundary: boundary, to: output)
        try appendField("section", section, boundary: boundary, to: output)
        if let expiryDate, !expiryDate.isEmpty {
            try appendField("contentDate", expiryDate, boundary: boundary, to: output)
        }
        try output.write(contentsOf: "--\(boundary)\r\n".data(using: .utf8)!)
        try output.write(contentsOf: "Content-Disposition: form-data; name=\"file\"; filename=\"\(uploadName)\"\r\n".data(using: .utf8)!)
        try output.write(contentsOf: "Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)

        let input = try FileHandle(forReadingFrom: fileURL)
        defer { try? input.close() }
        while let chunk = try input.read(upToCount: 1024 * 1024), !chunk.isEmpty {
            try output.write(contentsOf: chunk)
        }
        try output.write(contentsOf: "\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        try output.close()

        var request = URLRequest(url: mediaAPI)
        request.httpMethod = "POST"
        request.setValue("Bearer \(idToken)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        let (responseData, response) = try await URLSession.shared.upload(for: request, fromFile: bodyURL)
        guard let http = response as? HTTPURLResponse else { throw ParishMediaUploadError.invalidUploadResponse }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? JSONSerialization.jsonObject(with: responseData) as? [String: Any])?["error"] as? String
            throw ParishMediaUploadError.server(message ?? "R2 media upload failed (HTTP \(http.statusCode)).")
        }
        guard var result = try JSONSerialization.jsonObject(with: responseData) as? [String: Any],
              let rawMediaURL = result["url"] as? String,
              let mediaURL = URL(string: rawMediaURL),
              mediaURL.scheme?.lowercased() == "https",
              mediaURL.host != nil,
              mediaURL.user == nil,
              mediaURL.password == nil,
              let fileID = result["fileId"] as? String,
              !fileID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ParishMediaUploadError.invalidUploadResponse
        }
        result["type"] = result["type"] as? String ?? kind.label
        result["mimeType"] = result["mimeType"] as? String ?? mimeType
        result["name"] = fileURL.lastPathComponent
        return result
    }

    private static func appendField(_ name: String, _ value: String, boundary: String, to handle: FileHandle) throws {
        try handle.write(contentsOf: "--\(boundary)\r\n".data(using: .utf8)!)
        try handle.write(contentsOf: "Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".data(using: .utf8)!)
        try handle.write(contentsOf: value.data(using: .utf8)!)
        try handle.write(contentsOf: "\r\n".data(using: .utf8)!)
    }

    private static func mimeTypeFor(_ url: URL, kind: ParishMediaKind) -> String {
        switch url.pathExtension.lowercased() {
        case "jpg", "jpeg": return "image/jpeg"
        case "png": return "image/png"
        case "gif": return "image/gif"
        case "webp": return "image/webp"
        case "heic": return "image/heic"
        case "mp4", "m4v": return kind == .audio ? "audio/mp4" : "video/mp4"
        case "mov": return "video/quicktime"
        case "webm": return kind == .audio ? "audio/webm" : "video/webm"
        case "mp3": return "audio/mpeg"
        case "m4a": return "audio/mp4"
        case "wav": return "audio/wav"
        case "aac": return "audio/aac"
        case "ogg", "oga": return "audio/ogg"
        case "pdf": return "application/pdf"
        default: return "application/octet-stream"
        }
    }
}

private enum ParishMediaUploadError: LocalizedError {
    case invalidFileSize(String, Int)
    case unsupportedFileType(String)
    case invalidUploadResponse
    case temporaryFileCreationFailed
    case server(String)

    var errorDescription: String? {
        switch self {
        case .invalidFileSize(let kind, let maximum):
            return "The \(kind) file must be between 1 byte and \(maximum / 1024 / 1024) MB."
        case .unsupportedFileType(let kind):
            return "This \(kind) file format is not supported."
        case .invalidUploadResponse:
            return "R2 did not return a valid media URL and file ID."
        case .temporaryFileCreationFailed:
            return "Could not prepare the media file for upload."
        case .server(let message):
            return message
        }
    }
}
