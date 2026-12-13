import Foundation
import Combine
import UserNotifications

struct ParishPersonalReminder: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let body: String
    let section: String
    let date: String
    let time: String
    let fireAt: Date
    let leadMinutes: Int
}

@MainActor
final class ParishLocalReminderStore: ObservableObject {
    @Published private(set) var reminders: [ParishPersonalReminder] = []

    private let storageKey = "parish.personalReminders.v1"
    private let identifierPrefix = "parish-personal-reminder-"

    init() {
        load()
        reminders.removeAll { $0.fireAt <= Date() }
        persist()
    }

    func schedule(
        id: String,
        title: String,
        location: String,
        section: ParishSection,
        date: String,
        time: String,
        leadMinutes: Int,
        language: ParishLanguage
    ) async throws {
        let preferences = UserDefaults.standard.dictionary(forKey: "parish.notificationPreferences") as? [String: Bool] ?? [:]
        guard preferences["reminders"] ?? true else {
            throw ParishReminderError.disabled
        }

        let eventDate = try Self.eventDate(date: date, time: time)
        let fireAt = eventDate.addingTimeInterval(TimeInterval(-leadMinutes * 60))
        guard fireAt > Date() else { throw ParishReminderError.past }

        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            guard granted else { throw ParishReminderError.permissionDenied }
        } else if settings.authorizationStatus == .denied {
            throw ParishReminderError.permissionDenied
        }

        let reminderID = id + "-\(leadMinutes)"
        let requestID = identifierPrefix + reminderID
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(
            withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(identifierPrefix + id + "-") }
        )
        reminders.removeAll { $0.id.hasPrefix(id + "-") }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = location.isEmpty
            ? Self.bodyText(language: language)
            : location
        content.sound = .default
        content.userInfo = [
            "type": "personal_reminder",
            "reminderId": reminderID,
            "section": section.rawValue,
            "massDate": date
        ]

        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: fireAt
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        try await center.add(UNNotificationRequest(identifier: requestID, content: content, trigger: trigger))

        reminders.removeAll { $0.id == reminderID }
        reminders.append(ParishPersonalReminder(
            id: reminderID,
            title: title,
            body: content.body,
            section: section.rawValue,
            date: date,
            time: time,
            fireAt: fireAt,
            leadMinutes: leadMinutes
        ))
        reminders.sort { $0.fireAt < $1.fireAt }
        persist()
    }

    func cancel(_ reminder: ParishPersonalReminder) async {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: [identifierPrefix + reminder.id]
        )
        reminders.removeAll { $0.id == reminder.id }
        persist()
    }

    func clear() {
        reminders = []
        persist()
    }

    static func cancelAll() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let prefix = "parish-personal-reminder-"
        center.removePendingNotificationRequests(
            withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
        )
        // Remove notifications already delivered to Notification Center as well;
        // otherwise a deleted account can leave personal reminder alerts visible.
        let delivered = await center.deliveredNotifications()
        center.removeDeliveredNotifications(
            withIdentifiers: delivered.map(\.request.identifier).filter { $0.hasPrefix(prefix) }
        )
        UserDefaults.standard.removeObject(forKey: "parish.personalReminders.v1")
        NotificationCenter.default.post(name: .parishPersonalRemindersCleared, object: nil)
    }

    /// Clears all locally retained notification state after the account itself is deleted.
    /// This is intentionally separate from cancelAll(), which is also used when a user
    /// disables only personal reminders and must not erase their other notification choices.
    static func clearForAccountDeletion() async {
        await cancelAll()
        UserDefaults.standard.removeObject(forKey: "parish.notificationPreferences")
        UserDefaults.standard.removeObject(forKey: "parish.apns.deviceToken")
        UserDefaults.standard.removeObject(forKey: "parish.fcm.registrationToken")
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([ParishPersonalReminder].self, from: data) else {
            reminders = []
            return
        }
        reminders = decoded.sorted { $0.fireAt < $1.fireAt }
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(reminders) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private static func eventDate(date: String, time: String) throws -> Date {
        let parts = time.split(separator: ":")
        guard parts.count >= 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1]),
              (0...23).contains(hour),
              (0...59).contains(minute) else {
            throw ParishReminderError.invalidDate
        }
        let dateParts = date.split(separator: "-")
        guard dateParts.count == 3,
              let year = Int(dateParts[0]),
              let month = Int(dateParts[1]),
              let day = Int(dateParts[2]) else {
            throw ParishReminderError.invalidDate
        }
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        guard let value = Calendar.current.date(from: components) else {
            throw ParishReminderError.invalidDate
        }
        return value
    }

    private static func bodyText(language: ParishLanguage) -> String {
        switch language {
        case .arabic: return "حان موعد النشاط الرعوي الذي اخترت التذكير به."
        case .french: return "Votre événement paroissial approche."
        case .italian: return "Il tuo evento parrocchiale sta per iniziare."
        case .english: return "Your parish event is coming up."
        }
    }
}

enum ParishReminderError: LocalizedError {
    case disabled
    case past
    case permissionDenied
    case invalidDate

    var errorDescription: String? {
        switch self {
        case .disabled: return "Personal reminders are disabled in notification settings."
        case .past: return "This event time has already passed."
        case .permissionDenied: return "Notification permission was not granted."
        case .invalidDate: return "The event date or time is invalid."
        }
    }
}

extension Notification.Name {
    static let parishPersonalRemindersCleared = Notification.Name("parishPersonalRemindersCleared")
}
