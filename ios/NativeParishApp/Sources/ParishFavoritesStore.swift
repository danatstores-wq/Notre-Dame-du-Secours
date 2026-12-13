import Foundation
import Combine

struct ParishFavoritePrayer: Codable, Identifiable, Equatable {
    var id: String
    var title: [String: String]
    var text: [String: String]
    var categoryTitle: [String: String]
    var kind: String

    private enum CodingKeys: String, CodingKey {
        case id, title, text, categoryTitle, kind
    }

    init(id: String, title: [String: String], text: [String: String], categoryTitle: [String: String], kind: String = "prayer") {
        self.id = id
        self.title = title
        self.text = text
        self.categoryTitle = categoryTitle
        self.kind = kind
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        title = try values.decode([String: String].self, forKey: .title)
        text = try values.decode([String: String].self, forKey: .text)
        categoryTitle = try values.decode([String: String].self, forKey: .categoryTitle)
        kind = try values.decodeIfPresent(String.self, forKey: .kind) ?? "prayer"
    }
}

@MainActor
final class ParishFavoritesStore: ObservableObject {
    @Published private(set) var prayers: [ParishFavoritePrayer] = []
    private let storageKey = "parish.favoritePrayers"

    init() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([ParishFavoritePrayer].self, from: data) else { return }
        prayers = saved
    }

    func contains(_ id: String) -> Bool { prayers.contains { $0.id == id } }

    func toggle(_ prayer: ParishFavoritePrayer) {
        if contains(prayer.id) {
            prayers.removeAll { $0.id == prayer.id }
        } else {
            prayers.insert(prayer, at: 0)
        }
        persist()
    }

    func remove(_ id: String) {
        prayers.removeAll { $0.id == id }
        persist()
    }

    func clear() {
        prayers = []
        UserDefaults.standard.removeObject(forKey: storageKey)
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(prayers) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }
}
