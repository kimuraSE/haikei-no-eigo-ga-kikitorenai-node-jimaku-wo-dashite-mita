import Testing
@testable import Presentation
import Application
import Domain

private let chrome = AudioApp(bundleID: "com.google.Chrome", name: "Google Chrome")

@MainActor
final class RecordingAlerts: AlertPresenting {
    var confirmed: [ConfirmAlert] = []
    var informed: [InfoAlert] = []
    var answer = true

    func confirm(_ alert: ConfirmAlert) async -> Bool {
        confirmed.append(alert)
        return answer
    }

    func inform(_ alert: InfoAlert) {
        informed.append(alert)
    }
}

private func board(_ events: [TranscriptEvent], translations: [Int: TranslationState] = [:]) -> SubtitleBoard {
    var board = SubtitleBoard()
    events.forEach { board.apply($0) }
    for (id, state) in translations {
        board.attach(state, to: SentenceID(id))
    }
    return board
}

@MainActor
@Suite("CaptionPresenter: 字幕の行")
struct SubtitleLinesTests {
    @Test("確定文の英文と訳、認識途中の文を上から順に並べる")
    func ordersLines() {
        let presenter = CaptionPresenter()
        presenter.present(settings: AppSettings())
        presenter.present(board: board([.finalized("A."), .volatile("b is")], translations: [0: .done("エー")]))

        #expect(presenter.subtitle.lines.map(\.text) == ["A.", "エー", "b is"])
        #expect(presenter.subtitle.lines.map(\.kind) == [.english, .japanese, .volatile])
    }

    @Test("日本語オフでは訳の行が出ず、行が詰まる")
    func hidesJapanese() {
        let presenter = CaptionPresenter()
        presenter.present(settings: AppSettings(showsJapanese: false))
        presenter.present(board: board([.finalized("A."), .finalized("B.")], translations: [0: .done("エー"), 1: .pending]))

        #expect(presenter.subtitle.lines.map(\.text) == ["A.", "B."])
        #expect(!presenter.subtitle.lines.contains { $0.kind == .japanese || $0.kind == .translating })
    }

    @Test("翻訳中は印を出し、失敗・翻訳なしの文は訳の行を出さない")
    func translationStates() {
        let presenter = CaptionPresenter()
        presenter.present(settings: AppSettings())
        presenter.present(board: board([.finalized("A."), .finalized("B.")], translations: [0: .failed]))

        #expect(presenter.subtitle.lines.map(\.kind) == [.english, .english, .translating])
    }

    @Test("最新の確定文と認識途中の文だけを強調する")
    func emphasizesNewest() {
        let presenter = CaptionPresenter()
        presenter.present(settings: AppSettings())
        presenter.present(board: board([.finalized("B."), .finalized("C."), .volatile("d")], translations: [0: .done("ビー"), 1: .done("シー")]))

        let emphasized = presenter.subtitle.lines.filter(\.isEmphasized).map(\.text)
        #expect(emphasized == ["C.", "シー", "d"])
    }

    @Test("文がまだないときは待機中の行を出し、停止中は何も出さない")
    func waitingLine() {
        let presenter = CaptionPresenter()
        presenter.present(settings: AppSettings(targetApp: chrome))
        #expect(presenter.subtitle.lines.isEmpty)

        presenter.present(state: .preparing(chrome))
        #expect(presenter.subtitle.lines.map(\.text) == ["字幕を準備しています…"])
        #expect(presenter.subtitle.lines.map(\.kind) == [.waiting])

        presenter.present(state: .running(chrome))
        #expect(presenter.subtitle.lines.map(\.text) == ["音声を待っています…"])

        presenter.present(board: board([.volatile("hello")]))
        #expect(presenter.subtitle.lines.map(\.kind) == [.volatile])

        presenter.present(board: SubtitleBoard())
        presenter.present(state: .idle(lastStop: nil))
        #expect(presenter.subtitle.lines.isEmpty)
    }

    @Test("停止で空の内容を受け取ると、前の英文・訳・認識途中の文が行から消える")
    func clearedBoardRemovesText() {
        let presenter = CaptionPresenter()
        presenter.present(settings: AppSettings(targetApp: chrome))
        presenter.present(state: .running(chrome))
        var shown = board([.finalized("Secret."), .volatile("still talk")], translations: [0: .done("秘密")])
        presenter.present(board: shown)
        #expect(presenter.subtitle.lines.map(\.text) == ["Secret.", "秘密", "still talk"])

        shown.reset(translatesSentences: true)
        presenter.present(board: shown)
        presenter.present(state: .idle(lastStop: .sourceAppTerminated))

        #expect(presenter.subtitle.lines.isEmpty)
    }

    @Test("オーバーレイは準備中と実行中だけ表示する")
    func visibility() {
        let presenter = CaptionPresenter()
        presenter.present(settings: AppSettings(targetApp: chrome))
        #expect(presenter.subtitle.isVisible == false)

        presenter.present(state: .preparing(chrome))
        #expect(presenter.subtitle.isVisible == true)

        presenter.present(state: .running(chrome))
        #expect(presenter.subtitle.isVisible == true)

        presenter.present(state: .idle(lastStop: nil))
        #expect(presenter.subtitle.isVisible == false)
    }

    @Test("保存位置を渡す")
    func position() {
        let presenter = CaptionPresenter()
        presenter.present(settings: AppSettings(overlayOrigin: ScreenPoint(x: 5, y: 6)))
        #expect(presenter.subtitle.savedPosition == OverlayPosition(x: 5, y: 6))
    }
}

@MainActor
@Suite("CaptionPresenter: メニュー")
struct MenuPresentationTests {
    @Test("対象アプリ未選択では開始できず、選ぶよう示す")
    func requiresTarget() {
        let presenter = CaptionPresenter()
        presenter.present(settings: .default)
        presenter.present(state: .idle(lastStop: nil))

        #expect(presenter.menu.canStartOrStop == false)
        #expect(presenter.menu.statusText == "対象アプリを選んでください")
    }

    @Test("実行中は「字幕を停止」になり、アイコンが変わる")
    func runningMenu() {
        let presenter = CaptionPresenter()
        presenter.present(settings: AppSettings(targetApp: chrome))
        let idleSymbol = presenter.menu.menuBarSymbol
        presenter.present(state: .running(chrome))

        #expect(presenter.menu.startStopTitle == "字幕を停止")
        #expect(presenter.menu.canStartOrStop)
        #expect(presenter.menu.menuBarSymbol != idleSymbol)
        #expect(presenter.menu.statusText == "Google Chrome の字幕を表示中")
    }

    @Test("準備中は押せない")
    func preparingMenu() {
        let presenter = CaptionPresenter()
        presenter.present(settings: AppSettings(targetApp: chrome))
        presenter.present(state: .preparing(chrome))
        #expect(presenter.menu.canStartOrStop == false)
    }

    @Test("停止理由を確認できる", arguments: [
        (StopReason.sourceAppTerminated, "対象アプリが終了したため、停止しました"),
        (StopReason.speechModelDeclined, "音声認識モデルが準備されていないため、開始できませんでした"),
        (StopReason.permissionDenied, "オーディオ録音が許可されていないため、開始できませんでした"),
    ])
    func stopReason(_ reason: StopReason, _ text: String) {
        let presenter = CaptionPresenter()
        presenter.present(settings: AppSettings(targetApp: chrome))
        presenter.present(state: .idle(lastStop: reason))
        #expect(presenter.menu.statusText == text)
        #expect(presenter.menu.startStopTitle == "字幕を開始")
    }

    @Test("日本語の状態をメニューに出す")
    func togglesState() {
        let presenter = CaptionPresenter()
        presenter.present(settings: AppSettings(showsJapanese: false))
        #expect(presenter.menu.showsJapanese == false)
    }

    @Test("対象アプリの一覧に、再生を止めた選択中のアプリも残す")
    func keepsSelectedAppInChoices() {
        let presenter = CaptionPresenter()
        presenter.present(settings: AppSettings(targetApp: chrome))
        presenter.present(apps: [AudioApp(bundleID: "com.apple.Music", name: "ミュージック")])

        #expect(presenter.menu.apps.map(\.id) == ["com.apple.Music", "com.google.Chrome"])
        #expect(presenter.menu.apps.first { $0.isSelected }?.id == "com.google.Chrome")
    }
}

@MainActor
@Suite("CaptionPresenter: ダイアログ")
struct AlertTests {
    @Test("録音の許可がなくて止まったら、システム設定への案内を出す")
    func permissionGuide() {
        let presenter = CaptionPresenter()
        let alerts = RecordingAlerts()
        presenter.alerts = alerts
        presenter.present(settings: AppSettings(targetApp: chrome))
        presenter.present(state: .idle(lastStop: .permissionDenied))

        #expect(alerts.informed.count == 1)
        #expect(alerts.informed.first?.actionURL == CaptionPresenter.audioCaptureSettingsURL)
        #expect(presenter.menu.needsPermissionGuide)
    }

    @Test("モデルのダウンロードの同意はダイアログで尋ねる")
    func asksConsent() async {
        let presenter = CaptionPresenter()
        let alerts = RecordingAlerts()
        alerts.answer = false
        presenter.alerts = alerts

        #expect(await presenter.confirmDownload(of: .translation) == false)
        #expect(alerts.confirmed.first?.cancelTitle == "英語だけで始める")
    }

    @Test("ダイアログを出せないときは同意しないものとして扱う")
    func noAlertsMeansNo() async {
        #expect(await CaptionPresenter().confirmDownload(of: .speech) == false)
    }
}
