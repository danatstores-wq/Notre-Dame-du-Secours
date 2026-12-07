import Foundation
import FirebaseAuth

enum ParishMediaKind: Equatable {
    case image
    case video
    case audio

    var maximumBytes: Int {
        switch self {
        case .image: return 8 * 1024 * 1024
        case .video: return 100 * 1024 * 1024
        case .audio: return 20 * 1024 * 1024
        }
    }

    var label: String {
        switch self {
        case .image: return "image"
        case .video: return "video"
        case .audio: return "audio"
        }
    }
}

enum ParishImageKitUploader {
    private static let mediaAPI = URL(string: "https://notre-dame-media-api.notredamedusecours5.workers.dev/upload")!

    static func uploadAnnouncementAudio(fileURL: URL, expiryDate: String) async throws -> [String: Any] {
        try await upload(fileURL: fileURL, kind: .audio, section: "announcements", expiryDate: expiryDate)
    }

    static func uploadParishMedia(fileURL: URL, kind: ParishMediaKind, section: String = "parish") async throws -> [String: Any] {
        try await upload(fileURL: fileURL, kind: kind, section: section, expiryDate: nil)
    }

    private static func upload(fileURL: URL, kind: ParishMediaKind, section: String, expiryDate: String?) async throws -> [String: Any] {
        guard let user = Auth.auth().currentUser else { throw ParishBackendError.signInRequired }
        try await user.reload()
        guard user.email?.lowercased() == "notredamedusecours5@gmail.com", user.isEmailVerified else {
            throw ParishBackendError.priestAccessRequired
        }
        let attributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        let fileSize = (attributes[.size] as? NSNumber)?.intValue ?? 0
        guard fileSize > 0, fileSize <= kind.maximumBytes else {
            throw ParishImageKitError.invalidFileSize(kind.label, kind.maximumBytes)
        }
        let mimeType = mimeTypeFor(fileURL, kind: kind)
        guard mimeType != "application/octet-stream" else { throw ParishImageKitError.unsupportedFileType(kind.label) }

        let idToken = try await user.getIDToken(forcingRefresh: true)
        let boundary = "ParishR2-\\(UUID().uuidString)"
        var body = Data()
        appendField("kind", kind.label, boundary: boundary, to: &body)
        appendField("section", section, boundary: boundary, to: &body)
        if let expiryDate, !expiryDate.isEmpty { appendField("expiryDate", expiryDate, boundary: boundary, to: &body) }
        let safeName = fileURL.lastPathComponent.unicodeScalars.map { scalar -> Character in
            CharacterSet.alphanumerics.contains(scalar) || "._-".unicodeScalars.contains(scalar) ? Character(scalar) : "_"
        }
        let uploadName = "\\(Int(Date().timeIntervalSince1970 * 1000))-\\(String(safeName))"
        body.append("--\\(boundary)\\r\\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\\"file\\"; filename=\\"\\(uploadName)\\"\\r\\n".data(using: .utf8)!)
        body.append("Content-Type: \\(mimeType)\\r\\n\\r\\n".data(using: .utf8)!)
        body.append(try Data(contentsOf: fileURL))
        body.append("\\r\\n--\\(boundary)--\\r\\n".data(using: .utf8)!)

        var request = URLRequest(url: mediaAPI)
        request.httpMethod = "POST"
        request.setValue("Bearer \\(idToken)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\\(boundary)", forHTTPHeaderField: "Content-Type")
        let (responseData, response) = try await URLSession.shared.upload(for: request, from: body)
        guard let http = response as? HTTPURLResponse else { throw ParishImageKitError.invalidUploadResponse }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? JSONSerialization.jsonObject(with: responseData) as? [String: Any])?["error"] as? String
            throw ParishImageKitError.server(message ?? "R2 media upload failed (HTTP \\(http.statusCode)).")
        }
        guard var result = try JSONSerialization.jsonObject(with: responseData) as? [String: Any],
              result["url"] as? String != nil, result["fileId"] as? String != nil else {
            throw ParishImageKitError.invalidUploadResponse
        }
        result["type"] = result["type"] as? String ?? kind.label
        result["mimeType"] = result["mimeType"] as? String ?? mimeType
        return result
    }

    private static func appendField(_ name: String, _ value: String, boundary: String, to data: inout Data) {
        data.append("--\\(boundary)\\r\\n".data(using: .utf8)!)
        data.append("Content-Disposition: form-data; name=\\"\\(name)\\"\\r\\n\\r\\n".data(using: .utf8)!)
        data.append(value.data(using: .utf8)!)
        data.append("\\r\\n".data(using: .utf8)!)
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
        default: return "application/octet-stream"
        }
    }
}

private enum ParishImageKitError: LocalizedError {
    case invalidFileSize(String, Int)
    case unsupportedFileType(String)
    case invalidAuthorizationResponse
    case invalidUploadResponse
    case server(String)

    var errorDescription: String? {
        switch self {
        case .invalidFileSize(let kind, let maximum):
            return "The \(kind) file must be between 1 byte and \(maximum / 1024 / 1024) MB."
        case .unsupportedFileType(let kind):
            return "This \(kind) file format is not supported."
        case .invalidAuthorizationResponse:
            return "The ImageKit authorization service returned an invalid response."
        case .invalidUploadResponse:
            return "ImageKit did not return a valid media URL and file ID."
        case .server(let message):
            return message
        }
    }
}
