import Application
import Infrastructure
import Presentation
import UI

/// Composition Root: すべての依存をここで組み立てる（design D1）。ロジックは持たない。
@MainActor
final class AppContainer {
    static let shared = AppContainer()

    let presenter: CaptionPresenter
    let commands: CaptionCommands

    private let alerts = AppKitAlertPresenter()
    private let overlay: OverlayController
    private var appListRefresh: Task<Void, Never>?

    private init() {
        let presenter = CaptionPresenter()
        let preferences = Preferences(store: UserDefaultsSettingsStore(), output: presenter)
        let session = CaptionSession(
            speechSource: TapSpeechSource(),
            translator: AppleTranslator(),
            assets: AppleLanguageAssets(),
            preferences: preferences,
            output: presenter,
            consent: presenter
        )
        let commands = CaptionCommands(
            session: session,
            preferences: preferences,
            listAudioApps: ListAudioApps(catalog: CoreAudioAudioAppCatalog()),
            presenter: presenter
        )
        presenter.alerts = alerts

        self.presenter = presenter
        self.commands = commands
        self.overlay = OverlayController(viewModel: presenter.subtitle, commands: commands)
    }

    /// 起動時: 保存された設定を復元し、字幕パネルとショートカットを用意する。
    func launch() {
        commands.restore()
        overlay.show()
        ShortcutBindings.register(commands: commands)
        startRefreshingAppList()
    }

    /// メニューの対象アプリ一覧を数秒おきに取り直す（メニューを開いた瞬間に最新であるように）。
    private func startRefreshingAppList() {
        appListRefresh = Task { [commands] in
            while !Task.isCancelled {
                await commands.refreshApps()
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }
}
