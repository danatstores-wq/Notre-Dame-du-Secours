import Foundation

enum ParishAccess {
    private static let authorizedPriestEmails: Set<String> = [
        "notredamedusecours5@gmail.com",
        "abikhair2020@gmail.com"
    ]

    static func isPriestEmail(_ email: String?) -> Bool {
        guard let email else { return false }
        return authorizedPriestEmails.contains(email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
    }

    static func isVerifiedPriest(email: String?, emailVerified: Bool) -> Bool {
        isPriestEmail(email) && emailVerified
    }
}
