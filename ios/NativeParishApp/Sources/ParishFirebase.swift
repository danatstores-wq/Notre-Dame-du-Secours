import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import Foundation

enum ParishFirebase {
    private(set) static var isConfigured = false

    @discardableResult
    static func configure() -> Bool {
        if FirebaseApp.app() != nil {
            isConfigured = true
            return true
        }

        guard
            let path = Bundle.main.path(
                forResource: "GoogleService-Info",
                ofType: "plist",
                inDirectory: "Config"
            ),
            let options = FirebaseOptions(contentsOfFile: path)
        else {
            isConfigured = false
            return false
        }

        FirebaseApp.configure(options: options)
        isConfigured = true
        return true
    }

    static var auth: Auth {
        Auth.auth()
    }

    static var database: Firestore {
        Firestore.firestore()
    }
}
