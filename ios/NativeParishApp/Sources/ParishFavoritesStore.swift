import Foundation
import Combine

struct ParishFavoritePrayer: Codable, Identifiable, Equatable {
    var id: String
    var title: [String: String]
    var text: [String: String]
    var categoryTitle: [String: String]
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
