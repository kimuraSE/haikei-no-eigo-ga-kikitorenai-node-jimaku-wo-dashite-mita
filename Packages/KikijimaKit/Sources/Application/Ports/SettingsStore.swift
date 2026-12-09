import Domain

/// 設定を保存・読込する Port。
public protocol SettingsStore: Sendable {
    func load() -> AppSettings
    func save(_ settings: AppSettings)
}
