import Combine
import DivvaCore
import Foundation
import os

final class PreferencesStore: ObservableObject {
    private static let key = "preferences"
    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Divva", category: "preferences")

    @Published var preferences: Preferences {
        didSet { if preferences != oldValue { save() } }
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        guard let data = defaults.data(forKey: Self.key) else {
            preferences = Preferences()
            return
        }
        do {
            preferences = try JSONDecoder().decode(Preferences.self, from: data)
        } catch {
            Self.log.error("Unreadable preferences, keeping a backup and using defaults: \(error)")
            defaults.set(data, forKey: Self.key + ".unreadable")
            preferences = Preferences()
        }
    }

    private func save() {
        do {
            defaults.set(try JSONEncoder().encode(preferences), forKey: Self.key)
        } catch {
            Self.log.error("Could not save preferences: \(error)")
        }
    }
}
