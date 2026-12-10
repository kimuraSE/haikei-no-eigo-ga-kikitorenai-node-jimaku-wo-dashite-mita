import Foundation
import Testing
import Domain
@testable import Infrastructure

@Suite("UserDefaultsSettingsStore")
struct UserDefaultsSettingsStoreTests {
    private func makeDefaults() -> (UserDefaults, String) {
        let suite = "app.kikijima.tests.\(UUID().uuidString)"
        return (UserDefaults(suiteName: suite)!, suite)
    }

    @Test("何も保存されていなければ既定値を返す")
    func defaultsWhenEmpty() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(UserDefaultsSettingsStore(defaults: defaults).load() == .default)
    }

    @Test("保存した設定を別インスタンスで読み込める")
    func roundTrip() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AppSettings(
            overlayOrigin: ScreenPoint(x: 12, y: 34),
            isLocked: true,
            showsJapanese: false,
            targetApp: AudioApp(bundleID: "com.google.Chrome", name: "Google Chrome")
        )
        UserDefaultsSettingsStore(defaults: defaults).save(settings)
        #expect(UserDefaultsSettingsStore(defaults: defaults).load() == settings)
    }

    @Test("壊れたデータは既定値として扱う")
    func corruptedData() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data("not json".utf8), forKey: UserDefaultsSettingsStore.key)
        #expect(UserDefaultsSettingsStore(defaults: defaults).load() == .default)
    }
}
