import Testing
@testable import Application
import Domain

@MainActor
@Suite("CaptionSession: 開始と字幕の流れ")
struct CaptionSessionStartTests {
    @Test("モデルが導入済みなら確認なしに開始し、確定文に訳が付く")
    func startsAndTranslates() async {
        let h = Harness(events: [.volatile("So the"), .finalized("So the key idea.")])
        await h.session.start()

        #expect(h.session.state == .running(chrome))
        #expect(h.output.askedConsent.isEmpty)
        #expect(h.source.requestedApps == [chrome])
        #expect(await waitUntil { h.session.board.history.first?.translation == .done("訳:So the key idea.") })
        #expect(h.output.boards.last == h.session.board)
    }

    @Test("対象アプリが未選択なら開始しない")
    func requiresTargetApp() async {
        let h = Harness(settings: .default)
        await h.session.start()
        #expect(h.session.state == .idle(lastStop: nil))
        #expect(h.source.requestedApps.isEmpty)
    }

    @Test("実行中にもう一度 start しても何もしない")
    func ignoresSecondStart() async {
        let h = Harness()
        await h.session.start()
        await h.session.start()
        #expect(h.source.requestedApps.count == 1)
    }
}

@MainActor
@Suite("CaptionSession: 言語モデルの準備")
struct CaptionSessionAssetTests {
    @Test("音声認識モデルのダウンロードを断ると開始しない")
    func speechDeclined() async {
        let h = Harness(assets: FakeAssets(speech: .needsDownload))
        h.output.consentAnswers = [.speech: false]
        await h.session.start()

        #expect(h.output.askedConsent == [.speech])
        #expect(h.session.state == .idle(lastStop: .speechModelDeclined))
        #expect(h.source.requestedApps.isEmpty)
        #expect(h.assets.prepared.isEmpty)
    }

    @Test("音声認識モデルのダウンロードに同意すると準備してから開始する")
    func speechAccepted() async {
        let h = Harness(assets: FakeAssets(speech: .needsDownload))
        h.output.consentAnswers = [.speech: true]
        await h.session.start()

        #expect(h.assets.prepared == [.speech])
        #expect(h.session.state == .running(chrome))
        #expect(h.output.states.contains(.preparing(chrome)))
    }

    @Test("音声認識が使えない Mac では開始しない")
    func speechUnsupported() async {
        let h = Harness(assets: FakeAssets(speech: .unsupported))
        await h.session.start()
        #expect(h.session.state == .idle(lastStop: .speechUnsupported))
    }

    @Test("音声認識モデルの準備に失敗したら開始しない")
    func speechPrepareFails() async {
        let h = Harness(assets: FakeAssets(speech: .needsDownload, failingPrepare: [.speech]))
        h.output.consentAnswers = [.speech: true]
        await h.session.start()
        guard case .idle(lastStop: .failed?) = h.session.state else {
            Issue.record("失敗で待機に戻るはず: \(h.session.state)")
            return
        }
    }

    @Test("翻訳モデルのダウンロードを断ると英語だけで開始し、翻訳を依頼しない")
    func translationDeclined() async {
        let translator = FakeTranslator()
        let h = Harness(
            events: [.finalized("Hello.")],
            translator: translator,
            assets: FakeAssets(translation: .needsDownload)
        )
        h.output.consentAnswers = [.translation: false]
        await h.session.start()

        #expect(h.session.state == .running(chrome))
        #expect(await waitUntil { h.session.board.history.count == 1 })
        #expect(h.session.board.history.first?.translation == .notRequested)
        #expect(await translator.requests.isEmpty)
    }

    @Test("翻訳モデルのダウンロードに同意すると準備して訳つきで開始する")
    func translationAccepted() async {
        let h = Harness(events: [.finalized("Hello.")], assets: FakeAssets(translation: .needsDownload))
        h.output.consentAnswers = [.translation: true]
        await h.session.start()

        #expect(h.assets.prepared == [.translation])
        #expect(await waitUntil { h.session.board.history.first?.translation == .done("訳:Hello.") })
    }
}

@MainActor
@Suite("CaptionSession: 翻訳の対応付け")
struct CaptionSessionTranslationTests {
    @Test("訳が届く順番が入れ替わっても取り違えない")
    func outOfOrder() async {
        let translator = FakeTranslator(holding: ["A."])
        let h = Harness(events: [.finalized("A."), .finalized("B.")], translator: translator)
        await h.session.start()

        #expect(await waitUntil { h.session.board.history.last?.translation == .done("訳:B.") })
        #expect(h.session.board.history.first?.translation == .pending)

        #expect(await waitUntil { await translator.isWaiting("A.") })
        await translator.release("A.")
        #expect(await waitUntil { h.session.board.history.first?.translation == .done("訳:A.") })
        #expect(h.session.board.history.map(\.english) == ["A.", "B."])
    }

    @Test("1文の翻訳が失敗しても続く文は訳される")
    func failureIsIsolated() async {
        let h = Harness(
            events: [.finalized("A."), .finalized("B.")],
            translator: FakeTranslator(failing: ["A."])
        )
        await h.session.start()
        #expect(await waitUntil {
            h.session.board.history.map(\.translation) == [.failed, .done("訳:B.")]
        })
        #expect(h.session.state == .running(chrome))
    }

    @Test("押し出された後に届いた訳は表示されない")
    func evictedTranslationIsDropped() async {
        let translator = FakeTranslator(holding: ["A."])
        let h = Harness(events: [.finalized("A."), .finalized("B."), .finalized("C.")], translator: translator)
        await h.session.start()

        #expect(await waitUntil { h.session.board.history.map(\.english) == ["B.", "C."] })
        #expect(await waitUntil { await translator.isWaiting("A.") })
        await translator.release("A.")
        #expect(await waitUntil { h.session.translationTasks.isEmpty })
        #expect(!h.session.board.history.contains { $0.translation == .done("訳:A.") })
    }

    @Test("日本語を非表示にしても翻訳の依頼は続く")
    func keepsTranslatingWhileHidden() async {
        let translator = FakeTranslator()
        let h = Harness(events: [.finalized("Hidden.")], translator: translator)
        h.preferences.toggleJapanese()
        #expect(h.preferences.settings.showsJapanese == false)

        await h.session.start()
        #expect(await waitUntil { h.session.board.history.first?.translation == .done("訳:Hidden.") })
        #expect(await translator.requests == ["Hidden."])
    }
}

@MainActor
@Suite("CaptionSession: 停止と異常終了")
struct CaptionSessionStopTests {
    @Test("対象アプリが終了したら待機に戻り、理由を示す")
    func sourceAppTerminated() async {
        let h = Harness(events: [.finalized("Bye.")], ending: .fail(.sourceAppTerminated))
        await h.session.start()
        #expect(await waitUntil { h.session.state == .idle(lastStop: .sourceAppTerminated) })
        #expect(h.output.states.last == .idle(lastStop: .sourceAppTerminated))
    }

    @Test("録音の許可がなければ待機に戻り、理由を示す")
    func permissionDenied() async {
        let h = Harness(ending: .fail(.permissionDenied))
        await h.session.start()
        #expect(await waitUntil { h.session.state == .idle(lastStop: .permissionDenied) })
    }

    @Test("音声の入力が閉じたら待機に戻る")
    func sourceEnded() async {
        let h = Harness(ending: .finish)
        await h.session.start()
        #expect(await waitUntil { h.session.state == .idle(lastStop: .sourceEnded) })
    }

    @Test("stop で待機に戻り、音声の取得と翻訳を後始末する")
    func stopCancelsWork() async {
        let translator = FakeTranslator(holding: ["A."])
        let h = Harness(events: [.finalized("A.")], translator: translator)
        await h.session.start()
        #expect(await waitUntil { await translator.isWaiting("A.") })

        h.session.stop()

        #expect(h.session.state == .idle(lastStop: nil))
        #expect(h.session.translationTasks.isEmpty)
        #expect(await waitUntil { h.source.wasTerminated })
        await translator.release("A.")
        try? await Task.sleep(for: .milliseconds(20))
        #expect(h.session.board.history.isEmpty)
    }

    @Test("stop で字幕の内容が空になって表示側に渡る")
    func stopClearsBoard() async {
        let h = Harness(events: [.finalized("Secret."), .volatile("still talk")])
        await h.session.start()
        #expect(await waitUntil { h.session.board.volatileText == "still talk" })
        #expect(await waitUntil { h.session.board.history.first?.translation == .done("訳:Secret.") })

        h.session.stop()

        #expect(h.session.board.history.isEmpty)
        #expect(h.session.board.volatileText.isEmpty)
        #expect(h.output.boards.last?.history.isEmpty == true)
        #expect(h.output.boards.last?.volatileText.isEmpty == true)
    }

    @Test("対象アプリの終了で止まったときも字幕の内容が空になる")
    func abnormalStopClearsBoard() async {
        let h = Harness(events: [.finalized("Bye."), .volatile("and")], ending: .fail(.sourceAppTerminated))
        await h.session.start()
        #expect(await waitUntil { h.session.state == .idle(lastStop: .sourceAppTerminated) })

        #expect(h.session.board.history.isEmpty)
        #expect(h.session.board.volatileText.isEmpty)
        #expect(h.output.boards.last?.history.isEmpty == true)
        #expect(h.output.boards.last?.volatileText.isEmpty == true)
        #expect(h.output.boards.contains { !$0.history.isEmpty })
    }

    @Test("停止後にもう一度開始すると、前の字幕は消えて新しく始まる")
    func restartClearsBoard() async {
        let h = Harness(events: [.finalized("Same.")])
        await h.session.start()
        #expect(await waitUntil { h.session.board.history.count == 1 })
        h.session.stop()
        await h.session.start()
        #expect(await waitUntil { h.session.board.history.count == 1 })
        #expect(h.source.requestedApps.count == 2)
    }
}
