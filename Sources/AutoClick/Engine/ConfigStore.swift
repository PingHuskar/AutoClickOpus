import Foundation
import SwiftUI

@MainActor
final class ConfigStore: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var config: ClickConfig { didSet { save(config, key: "config") } }
    @Published var advanced: Bool { didSet { defaults.set(advanced, forKey: "advanced") } }
    @Published var shortcut: Shortcut? {
        didSet {
            save(shortcut, key: "shortcut")
            defaults.set(true, forKey: "shortcutSet")
            HotKeyCenter.shared.register(shortcut)
        }
    }
    @Published var showMenuBarIcon: Bool { didSet { defaults.set(showMenuBarIcon, forKey: "showMenuBarIcon") } }
    @Published var animateDockIcon: Bool { didSet { defaults.set(animateDockIcon, forKey: "animateDockIcon") } }

    init() {
        config = Self.load(ClickConfig.self, key: "config", from: defaults) ?? ClickConfig()
        advanced = defaults.bool(forKey: "advanced")
        if defaults.bool(forKey: "shortcutSet") {
            shortcut = Self.load(Shortcut.self, key: "shortcut", from: defaults)
        } else {
            shortcut = .defaultToggle
        }
        showMenuBarIcon = defaults.object(forKey: "showMenuBarIcon") as? Bool ?? true
        animateDockIcon = defaults.object(forKey: "animateDockIcon") as? Bool ?? true
    }

    /// A binding that ignores writes of an unchanged value (SwiftUI scene bindings write back eagerly,
    /// and `@Published` would otherwise fire on every write).
    func binding<T: Equatable>(_ keyPath: ReferenceWritableKeyPath<ConfigStore, T>) -> Binding<T> {
        Binding(
            get: { self[keyPath: keyPath] },
            set: { newValue in
                if self[keyPath: keyPath] != newValue { self[keyPath: keyPath] = newValue }
            }
        )
    }

    private func save<T: Encodable>(_ value: T?, key: String) {
        if let value, let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }

    private static func load<T: Decodable>(_ type: T.Type, key: String, from defaults: UserDefaults) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
