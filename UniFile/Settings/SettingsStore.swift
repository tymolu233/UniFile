import Combine
import Foundation

enum PlayerEnginePreference: String, Codable, CaseIterable, Identifiable {
    case auto
    case system
    case mpv

    var id: String { rawValue }
}

final class SettingsStore: ObservableObject {
    @Published var listing: ListingPreferences {
        didSet { persist() }
    }
    @Published var playerEngine: PlayerEnginePreference {
        didSet { persist() }
    }
    @Published var lastTab: Int {
        didSet { persist() }
    }

    private let defaults: UserDefaults
    private let listingKey = "unifile.listing"
    private let engineKey = "unifile.playerEngine"
    private let tabKey = "unifile.lastTab"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: listingKey),
           let decoded = try? JSONDecoder().decode(ListingPreferences.self, from: data) {
            listing = decoded
        } else {
            listing = ListingPreferences()
        }
        if let raw = defaults.string(forKey: engineKey),
           let engine = PlayerEnginePreference(rawValue: raw) {
            playerEngine = engine
        } else {
            playerEngine = .auto
        }
        lastTab = defaults.object(forKey: tabKey) as? Int ?? 0
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(listing) {
            defaults.set(data, forKey: listingKey)
        }
        defaults.set(playerEngine.rawValue, forKey: engineKey)
        defaults.set(lastTab, forKey: tabKey)
    }
}
