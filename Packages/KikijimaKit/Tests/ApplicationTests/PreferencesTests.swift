import Testing
@testable import Application
import Domain

@MainActor
@Suite("Preferences: 設定を変えるユースケース")
struct PreferencesTests {
    @Test("ToggleJapanese は保存して表示側に渡す")
    func toggleJapanese() {
        let h = Harness()
        h.preferences.toggleJapanese()
        #expect(h.store.current.showsJapanese == false)
        #expect(h.output.settings.last?.showsJapanese == false)
        h.preferences.toggleJapanese()
        #expect(h.store.current.showsJapanese == true)
    }

    @Test("ToggleLock は保存して表示側に渡す")
    func toggleLock() {
        let h = Harness()
        h.preferences.toggleLock()
        #expect(h.store.current.isLocked == true)
        #expect(h.output.settings.last?.isLocked == true)
    }

    @Test("MoveOverlay は位置を保存する。ロック中は無視する")
    func moveOverlay() {
        let h = Harness()
        h.preferences.moveOverlay(to: ScreenPoint(x: 10, y: 20))
        #expect(h.store.current.overlayOrigin == ScreenPoint(x: 10, y: 20))

        h.preferences.toggleLock()
        h.preferences.moveOverlay(to: ScreenPoint(x: 99, y: 99))
        #expect(h.store.current.overlayOrigin == ScreenPoint(x: 10, y: 20))
    }

    @Test("同じ位置への移動では保存しない")
    func moveToSameOriginDoesNotSave() {
        let h = Harness()
        h.preferences.moveOverlay(to: ScreenPoint(x: 1, y: 1))
        let saves = h.store.saveCount
        h.preferences.moveOverlay(to: ScreenPoint(x: 1, y: 1))
        #expect(h.store.saveCount == saves)
    }

    @Test("SelectAudioApp は対象アプリを保存し、再起動後も読み込まれる")
    func selectAudioAppPersists() {
        let h = Harness(settings: .default)
        let brave = AudioApp(bundleID: "com.brave.Browser", name: "Brave Browser")
        h.preferences.selectAudioApp(brave)
        #expect(h.store.current.targetApp == brave)

        let reloaded = Preferences(store: h.store, output: h.output)
        #expect(reloaded.settings.targetApp == brave)
    }
}

@Suite("ListAudioApps")
struct ListAudioAppsTests {
    struct Catalog: AudioAppCatalog {
        let apps: [AudioApp]
        func appsPlayingAudio() async -> [AudioApp] { apps }
    }

    @Test("名前順に並べて返す")
    func sortsByName() async {
        let list = ListAudioApps(catalog: Catalog(apps: [
            AudioApp(bundleID: "b", name: "Music"),
            AudioApp(bundleID: "a", name: "Google Chrome"),
        ]))
        #expect(await list().map(\.name) == ["Google Chrome", "Music"])
    }

    @Test("再生中のアプリがなければ空")
    func empty() async {
        #expect(await ListAudioApps(catalog: Catalog(apps: []))().isEmpty)
    }
}
