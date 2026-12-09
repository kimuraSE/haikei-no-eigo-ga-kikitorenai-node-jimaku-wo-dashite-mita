import Application
import Domain
import Foundation

/// 設定を UserDefaults に 1 つのキーで JSON として保存する（タスク 6.6 / design D11）。
public final class UserDefaultsSettingsStore: SettingsStore, @unchecked Sendable {
    public static let key = "app.kikijima.settings"

    // UserDefaults はスレッドセーフ。
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> AppSettings {
        guard let data = defaults.data(forKey: Self.key),
              let settings = try? JSONDecoder().decode(AppSettings.self, from: data)
        else {
            return .default
        }
        return settings
    }

    public func save(_ settings: AppSettings) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
