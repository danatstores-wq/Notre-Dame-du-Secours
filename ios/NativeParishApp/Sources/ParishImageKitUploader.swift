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
    private struct UploadAuthorization: Decodable {
        let token: String
        let expire: Int
        let signature: String
        let publicKey: String
    }

    static func uploadAnnouncementAudio(fileURL: URL, expiryDate: String) async throws -> [String: Any] {
        try await upload(fileURL: fileURL, kind: .audio, expiryDate: expiryDate)
    }

    static func uploadParishMedia(fileURL: URL, kind: ParishMediaKind) async throws -> [String: Any] {
        try await upload(fileURL: fileURL, kind: kind, expiryDate: nil)
    }

    private static func upload(fileURL: URL, kind: ParishMediaKind, expiryDate: String?) async throws -> [String: Any] {
        guard let user = Auth.auth().currentUser else {
            throw ParishBackendError.signInRequired
        }
        try await user.reload()
        guard user.email?.lowercased() == "notredamedusecours5@gmail.com",
              user.isEmailVerified else {
            throw ParishBackendError.priestAccessRequired
        }

        let attributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        let fileSize = (attributes[.size] as? NSNumber)?.intValue ?? 0
        guard fileSize > 0, fileSize <= kind.maximumBytes else {
            throw ParishImageKitError.invalidFileSize(kind.label, kind.maximumBytes)
        }
        let mimeType = mimeTypeFor(fileURL, kind: kind)
        guard mimeType != "application/octet-stream" else {
            throw ParishImageKitError.unsupportedFileType(kind.label)
        }

        let fileData = try Data(contentsOf: fileURL)
        let idToken = try await user.getIDToken(forcingRefresh: true)
        let authURL = URL(string: "https://falling-mountain-620d.notredamedusecours5.workers.dev/upload-auth")!
        var authRequest = URLRequest(url: authURL)
        authRequest.httpMethod = "POST"
        authRequest.setValue("Bearer \(idToken)", forHTTPHeaderField: "Authorization")

        let (authData, authResponse) = try await URLSession.shared.data(for: authRequest)
        guard let authHTTP = authResponse as? HTTPURLResponse else {
            throw ParishImageKitError.invalidAuthorizationResponse
        }
        guard (200..<300).contains(authHTTP.statusCode) else {
            let message = (try? JSONSerialization.jsonObject(with: authData) as? [String: Any])?["error"] as? String
            throw ParishImageKitError.server(message ?? "ImageKit authorization failed (\(authHTTP.statusCode)).")
        }
        let authorization = try JSONDecoder().decode(UploadAuthorization.self, from: authData)

        let boundary = "ParishBoundary-\(UUID().uuidString)"
        var body = Data()
        let safeName = fileURL.lastPathComponent.unicodeScalars.map { scalar -> Character in
            CharacterSet.alphanumerics.contains(scalar) || "._-".unicodeScalars.contains(scalar) ? Character(scalar) : "_"
        }
        let uploadName = "\(Int(Date().timeIntervalSince1970 * 1000))-\(String(safeName))"

        appendField("fileName", uploadName, boundary: boundary, to: &body)
        appendField("folder", "/parish-media", boundary: boundary, to: &body)
        appendField("useUniqueFileName", "true", boundary: boundary, to: &body)
        if let expiryDate, !expiryDate.isEmpty {
            appendField("tags", expiryTags(for: expiryDate), boundary: boundary, to: &body)
        }
        appendField("token", authorization.token, boundary: boundary, to: &body)
        appendField("expire", String(authorization.expire), boundary: boundary, to: &body)
        appendField("signature", authorization.signature, boundary: boundary, to: &body)
        appendField("publicKey", authorization.publicKey, boundary: boundary, to: &body)

        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(uploadName)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        body.append(fileData)
        body.append("\r\n".data(using: .utf8)!)
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)

        let uploadURL = URL(string: "https://upload.imagekit.io/api/v1/files/upload")!
        var uploadRequest = URLRequest(url: uploadURL)
        uploadRequest.httpMethod = "POST"
        uploadRequest.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        let (responseData, response) = try await URLSession.shared.upload(for: uploadRequest, from: body)
        guard let http = response as? HTTPURLResponse else {
            throw ParishImageKitError.invalidUploadResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? JSONSerialization.jsonObject(with: responseData) as? [String: Any])?["message"] as? String
            throw ParishImageKitError.server(message ?? "ImageKit upload failed (\(http.statusCode)).")
        }
        guard var result = try JSONSerialization.jsonObject(with: responseData) as? [String: Any],
              result["url"] as? String != nil,
              result["fileId"] as? String != nil else {
            throw ParishImageKitError.invalidUploadResponse
        }
        result["type"] = result["fileType"] as? String ?? kind.label
        result["mimeType"] = mimeType
        return result
    }

    private static func appendField(_ name: String, _ value: String, boundary: String, to data: inout Data) {
        data.append("--\(boundary)\r\n".data(using: .utf8)!)
        data.append("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".data(using: .utf8)!)
        data.append(value.data(using: .utf8)!)
        data.append("\r\n".data(using: .utf8)!)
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

    private static func expiryTags(for date: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        guard let parsed = formatter.date(from: String(date.prefix(10))),
              let deletionDate = Calendar(identifier: .gregorian).date(byAdding: .day, value: 30, to: parsed) else {
            return "[]"
        }
        formatter.dateFormat = "yyyyMMdd"
        return "[\"parish_delete_after_\(formatter.string(from: deletionDate))\"]"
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
