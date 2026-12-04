import Foundation
import SwiftUI

enum ParishLanguage: String, CaseIterable, Identifiable {
    case arabic = "ar"
    case english = "en"
    case french = "fr"
    case italian = "it"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .arabic: return "العربية"
        case .english: return "English"
        case .french: return "Français"
        case .italian: return "Italiano"
        }
    }

    var isRightToLeft: Bool { self == .arabic }
}

enum ParishSection: String, CaseIterable, Identifiable {
    case bible, rosary, massSchedule, announcements, prayerLibrary
    case prayerRequests, parishLife, saintsCalendar, candle, discoverFaith, ourChurch

    var id: String { rawValue }

    func title(for language: ParishLanguage) -> String {
        let values: [ParishLanguage: String]
        switch self {
        case .bible:
            values = [.arabic: "الكتاب المقدس", .english: "Bible", .french: "Bible", .italian: "Bibbia"]
        case .rosary:
            values = [.arabic: "المسبحة الوردية", .english: "Rosary", .french: "Chapelet", .italian: "Rosario"]
        case .massSchedule:
            values = [.arabic: "مواعيد القداديس", .english: "Mass Schedule", .french: "Horaires des messes", .italian: "Orari delle messe"]
        case .announcements:
            values = [.arabic: "إعلانات الكاهن", .english: "Priest Announcements", .french: "Annonces du curé", .italian: "Avvisi del parroco"]
        case .prayerLibrary:
            values = [.arabic: "مكتبة الصلاة", .english: "Prayer Library", .french: "Bibliothèque de prières", .italian: "Biblioteca delle preghiere"]
        case .prayerRequests:
            values = [.arabic: "طلبات الصلاة", .english: "Prayer Requests", .french: "Intentions de prière", .italian: "Richieste di preghiera"]
        case .parishLife:
            values = [.arabic: "حياة الرعية", .english: "Parish Life", .french: "Vie paroissiale", .italian: "Vita parrocchiale"]
        case .saintsCalendar:
            values = [.arabic: "روزنامة القديسين", .english: "Saints Calendar", .french: "Calendrier des saints", .italian: "Calendario dei santi"]
        case .candle:
            values = [.arabic: "إضاءة شمعة", .english: "Light a Candle", .french: "Allumer un cierge", .italian: "Accendi una candela"]
        case .discoverFaith:
            values = [.arabic: "اكتشف إيماننا", .english: "Discover Our Faith", .french: "Découvrir notre foi", .italian: "Scopri la nostra fede"]
        case .ourChurch:
            values = [.arabic: "كنيستنا", .english: "Our Church", .french: "Notre église", .italian: "La nostra chiesa"]
        }
        return values[language] ?? values[.english]!
    }

    var symbol: String {
        switch self {
        case .bible: return "book.closed.fill"
        case .rosary: return "circle.grid.3x3.fill"
        case .massSchedule: return "calendar"
        case .announcements: return "megaphone.fill"
        case .prayerLibrary: return "hands.sparkles.fill"
        case .prayerRequests: return "heart.text.square.fill"
        case .parishLife: return "person.3.fill"
        case .saintsCalendar: return "calendar.badge.clock"
        case .candle: return "flame.fill"
        case .discoverFaith: return "cross.case.fill"
        case .ourChurch: return "church"
        }
    }
}

enum ParishTextSize: String, CaseIterable, Identifiable {
    case small, normal, large
    var id: String { rawValue }
    var dynamicTypeSize: DynamicTypeSize {
        switch self {
        case .small: return .small
        case .normal: return .large
        case .large: return .xxxLarge
        }
    }
}

@MainActor
final class ParishAppState: ObservableObject {
    @Published var textSize: ParishTextSize {
        didSet { UserDefaults.standard.set(textSize.rawValue, forKey: "parish.textSize") }
    }
    @Published var language: ParishLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "parish.language") }
    }
    @Published var selectedSection: ParishSection?
    @Published var pendingMassDate: String?
    @Published var pendingMassID: String?

    init() {
        // Arabic is the parish's default language on a fresh installation.
        // Existing user selections remain preserved in UserDefaults.
        let saved = UserDefaults.standard.string(forKey: "parish.language") ?? ParishLanguage.arabic.rawValue
        let savedTextSize = UserDefaults.standard.string(forKey: "parish.textSize") ?? ParishTextSize.normal.rawValue
        self.language = ParishLanguage(rawValue: saved) ?? .arabic
        self.textSize = ParishTextSize(rawValue: savedTextSize) ?? .normal
        ParishFirebase.configure()
    }

    func select(_ section: ParishSection) {
        selectedSection = section
    }
}
