import Foundation
import Testing
@testable import Domain

@Suite("AppSettings")
struct AppSettingsTests {
    @Test("既定値: 位置なし・編集モード・日本語表示・対象アプリなし")
    func defaults() {
        let settings = AppSettings.default
        #expect(settings.overlayOrigin == nil)
        #expect(settings.isLocked == false)
        #expect(settings.showsJapanese == true)
        #expect(settings.targetApp == nil)
    }

    @Test("Codable で往復できる", arguments: [
        AppSettings.default,
        AppSettings(
            overlayOrigin: ScreenPoint(x: 120, y: 64),
            isLocked: true,
            showsJapanese: false,
            targetApp: AudioApp(bundleID: "com.google.Chrome", name: "Google Chrome")
        ),
    ])
    func roundTrip(_ settings: AppSettings) throws {
        let data = try JSONEncoder().encode(settings)
        #expect(try JSONDecoder().decode(AppSettings.self, from: data) == settings)
    }
}
