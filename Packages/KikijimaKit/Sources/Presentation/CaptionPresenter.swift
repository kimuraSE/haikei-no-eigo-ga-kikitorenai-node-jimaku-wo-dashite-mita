import Foundation
import Application
import Domain

/// ユースケースの出力を表示用の ViewModel に変換する Presenter。
@MainActor
public final class CaptionPresenter: CaptionOutput, UserConsent {
    public let subtitle: SubtitleViewModel
    public let menu: MenuViewModel
    public weak var alerts: (any AlertPresenting)?

    /// 録音の許可を与える場所（システム設定 > プライバシーとセキュリティ > 画面とシステムオーディオの録音）。
    public static let audioCaptureSettingsURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
    )!

    private var board = SubtitleBoard()
    private var settings = AppSettings.default
    private var state = SessionState.idle(lastStop: nil)
    private var availableApps: [AudioApp] = []

    public init(subtitle: SubtitleViewModel = SubtitleViewModel(), menu: MenuViewModel = MenuViewModel()) {
        self.subtitle = subtitle
        self.menu = menu
        refresh()
    }

    // MARK: - CaptionOutput

    public func present(board: SubtitleBoard) {
        self.board = board
        refreshSubtitle()
    }

    public func present(state: SessionState) {
        let previous = self.state
        self.state = state
        refresh()
        if state == .idle(lastStop: .permissionDenied), previous != state {
            alerts?.inform(Self.permissionAlert)
        }
    }

    public func present(settings: AppSettings) {
        self.settings = settings
        refresh()
    }

    // MARK: - UserConsent

    public func confirmDownload(of kind: AssetKind) async -> Bool {
        guard let alerts else { return false }
        return await alerts.confirm(Self.downloadAlert(for: kind))
    }

    // MARK: - 対象アプリの一覧

    func present(apps: [AudioApp]) {
        availableApps = apps
        refreshMenu()
    }

    // MARK: - 変換

    private func refresh() {
        refreshSubtitle()
        refreshMenu()
    }

    private func refreshSubtitle() {
        subtitle.isLocked = settings.isLocked
        subtitle.savedPosition = settings.overlayOrigin.map { OverlayPosition(x: $0.x, y: $0.y) }
        let isActive = !state.isIdle
        subtitle.isVisible = isActive || !settings.isLocked
        subtitle.lines = Self.lines(for: board, showsJapanese: settings.showsJapanese)
        if subtitle.lines.isEmpty, !settings.isLocked {
            subtitle.lines = Self.sampleLines(showsJapanese: settings.showsJapanese)
        }
    }

    private func refreshMenu() {
        menu.showsJapanese = settings.showsJapanese
        menu.isLocked = settings.isLocked
        menu.targetAppName = settings.targetApp?.name

        var choices = availableApps
        if let target = settings.targetApp, !choices.contains(where: { $0.bundleID == target.bundleID }) {
            choices.append(target)
        }
        menu.apps = choices.map {
            AppChoice(id: $0.bundleID, name: $0.name, isSelected: $0.bundleID == settings.targetApp?.bundleID)
        }

        switch state {
        case .idle(let lastStop):
            menu.isRunning = false
            menu.startStopTitle = "字幕を開始"
            menu.canStartOrStop = settings.targetApp != nil
            menu.needsPermissionGuide = lastStop == .permissionDenied
            if let lastStop {
                menu.statusText = Self.describe(lastStop)
            } else if settings.targetApp == nil {
                menu.statusText = "対象アプリを選んでください"
            } else {
                menu.statusText = nil
            }
        case .preparing(let app):
            menu.isRunning = false
            menu.startStopTitle = "準備中…"
            menu.canStartOrStop = false
            menu.needsPermissionGuide = false
            menu.statusText = "\(app.name) の字幕を準備しています"
        case .running(let app):
            menu.isRunning = true
            menu.startStopTitle = "字幕を停止"
            menu.canStartOrStop = true
            menu.needsPermissionGuide = false
            menu.statusText = "\(app.name) の字幕を表示中"
        }
    }

    static func lines(for board: SubtitleBoard, showsJapanese: Bool) -> [SubtitleViewModel.Line] {
        var lines: [SubtitleViewModel.Line] = []
        for (index, sentence) in board.history.enumerated() {
            let isNewest = index == board.history.count - 1
            lines.append(.init(id: "\(sentence.id)-en", text: sentence.english, kind: .english, isEmphasized: isNewest))
            guard showsJapanese else { continue }
            switch sentence.translation {
            case .pending:
                lines.append(.init(id: "\(sentence.id)-ja", text: "…", kind: .translating, isEmphasized: isNewest))
            case .done(let japanese):
                lines.append(.init(id: "\(sentence.id)-ja", text: japanese, kind: .japanese, isEmphasized: isNewest))
            case .failed, .notRequested:
                break
            }
        }
        if !board.volatileText.isEmpty {
            lines.append(.init(id: "volatile", text: board.volatileText, kind: .volatile, isEmphasized: true))
        }
        return lines
    }

    static func sampleLines(showsJapanese: Bool) -> [SubtitleViewModel.Line] {
        var lines: [SubtitleViewModel.Line] = [
            .init(id: "sample-en", text: "Drag this box to where you want subtitles.", kind: .sample, isEmphasized: true),
        ]
        if showsJapanese {
            lines.append(.init(id: "sample-ja", text: "この枠をドラッグして、字幕を出したい位置に置いてください", kind: .sample, isEmphasized: true))
        }
        return lines
    }

    static func describe(_ reason: StopReason) -> String {
        switch reason {
        case .permissionDenied:
            "オーディオ録音が許可されていないため、開始できませんでした"
        case .sourceAppNotPlaying:
            "対象アプリが音声を再生していないため、開始できませんでした"
        case .sourceAppTerminated:
            "対象アプリが終了したため、停止しました"
        case .sourceEnded:
            "音声の入力が終わったため、停止しました"
        case .speechModelDeclined:
            "音声認識モデルが準備されていないため、開始できませんでした"
        case .speechUnsupported:
            "この Mac では英語の音声認識を利用できません"
        case .failed(let message):
            "エラーのため停止しました: \(message)"
        }
    }

    static func downloadAlert(for kind: AssetKind) -> ConfirmAlert {
        switch kind {
        case .speech:
            ConfirmAlert(
                title: "英語の音声認識モデルをダウンロードしますか？",
                message: "字幕を表示するには、端末内で動く英語の音声認識モデルが必要です。ダウンロードは macOS が行い、以後はオフラインでも使えます。",
                confirmTitle: "ダウンロード",
                cancelTitle: "やめる"
            )
        case .translation:
            ConfirmAlert(
                title: "英語→日本語の翻訳モデルをダウンロードしますか？",
                message: "日本語訳を表示するには、端末内で動く翻訳モデルが必要です。ダウンロードしない場合は、英語だけで字幕を表示します。",
                confirmTitle: "ダウンロード",
                cancelTitle: "英語だけで始める"
            )
        }
    }

    static let permissionAlert = InfoAlert(
        title: "オーディオ録音の許可が必要です",
        message: "他のアプリが再生している音声を字幕にするには、「システム設定 > プライバシーとセキュリティ > 画面とシステムオーディオの録音」の「システムオーディオ録音のみ」で Kikijima を許可してください。許可した後、もう一度「字幕を開始」を選んでください。",
        actionTitle: "システム設定を開く",
        actionURL: audioCaptureSettingsURL
    )
}
