import Domain

/// 設定の読み書きと、設定を変えるユースケース
/// （ToggleJapanese / MoveOverlay / SelectAudioApp）。
@MainActor
public final class Preferences {
    public private(set) var settings: AppSettings

    private let store: any SettingsStore
    private weak var output: (any CaptionOutput)?

    public init(store: any SettingsStore, output: any CaptionOutput) {
        self.store = store
        self.output = output
        self.settings = store.load()
    }

    /// 起動時に現在の設定を表示側へ渡す。
    public func publish() {
        output?.present(settings: settings)
    }

    /// ToggleJapanese: 日本語訳の表示/非表示を切り替える。翻訳そのものは止めない。
    public func toggleJapanese() {
        update { $0.showsJapanese.toggle() }
    }

    /// MoveOverlay: 字幕を動かした位置を保存する。
    public func moveOverlay(to origin: ScreenPoint) {
        guard settings.overlayOrigin != origin else { return }
        update { $0.overlayOrigin = origin }
    }

    /// SelectAudioApp: 字幕の対象アプリを選ぶ。
    public func selectAudioApp(_ app: AudioApp) {
        update { $0.targetApp = app }
    }

    private func update(_ change: (inout AppSettings) -> Void) {
        var next = settings
        change(&next)
        guard next != settings else { return }
        settings = next
        store.save(next)
        output?.present(settings: next)
    }
}
