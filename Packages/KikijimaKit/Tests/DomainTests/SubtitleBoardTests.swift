import Testing
@testable import Domain

@Suite("SubtitleBoard: 字幕の並べ方")
struct SubtitleBoardTests {
    @Test("volatile は認識途中の行を置き換える")
    func volatileReplacesCurrentLine() {
        var board = SubtitleBoard()
        board.apply(.volatile("so the"))
        board.apply(.volatile("so the key idea"))
        #expect(board.volatileText == "so the key idea")
        #expect(board.history.isEmpty)
    }

    @Test("finalized は確定文になり、認識途中の行を空にする")
    func finalizedMovesToHistory() {
        var board = SubtitleBoard()
        board.apply(.volatile("so the key"))
        let added = board.apply(.finalized("So the key idea is latency."))
        #expect(board.volatileText.isEmpty)
        #expect(board.history.map(\.english) == ["So the key idea is latency."])
        #expect(added.map(\.english) == ["So the key idea is latency."])
        #expect(added.first?.translation == .pending)
    }

    @Test("3文目が確定すると最古の文が消える（spec: 直前の確定文を最大2文まで残す）")
    func dropsOldestBeyondLimit() {
        var board = SubtitleBoard()
        board.apply(.finalized("A."))
        board.apply(.finalized("B."))
        board.apply(.finalized("C."))
        #expect(board.history.map(\.english) == ["B.", "C."])
    }

    @Test("1回の確定に複数の文があれば分けて追加し、表示に残る文だけを返す")
    func splitsFinalizedTextAndReturnsVisibleOnly() {
        var board = SubtitleBoard()
        let added = board.apply(.finalized("One. Two. Three."))
        #expect(board.history.map(\.english) == ["Two.", "Three."])
        #expect(added.map(\.english) == ["Two.", "Three."])
    }

    @Test("空白だけの確定は文を増やさない")
    func emptyFinalizedAddsNothing() {
        var board = SubtitleBoard()
        board.apply(.volatile("uh"))
        let added = board.apply(.finalized("  "))
        #expect(added.isEmpty)
        #expect(board.history.isEmpty)
        #expect(board.volatileText.isEmpty)
    }

    @Test("無音の間（新しい出来事がない間）は直前の字幕が残る")
    func keepsLastSubtitleDuringSilence() {
        var board = SubtitleBoard()
        board.apply(.finalized("Last sentence."))
        let snapshot = board
        #expect(board == snapshot)
        #expect(board.history.map(\.english) == ["Last sentence."])
    }

    @Test("翻訳しない設定なら文は notRequested で作られる")
    func notRequestedWhenTranslationDisabled() {
        var board = SubtitleBoard(translatesSentences: false)
        let added = board.apply(.finalized("Hello."))
        #expect(added.first?.translation == .notRequested)
    }
}

@Suite("SubtitleBoard: 翻訳の対応付け")
struct SubtitleBoardTranslationTests {
    @Test("訳が届く順番が入れ替わっても取り違えない")
    func outOfOrderTranslations() throws {
        var board = SubtitleBoard()
        let a = try #require(board.apply(.finalized("A.")).first)
        let b = try #require(board.apply(.finalized("B.")).first)
        board.attach(.done("ビー"), to: b.id)
        board.attach(.done("エー"), to: a.id)
        #expect(board.history.map(\.translation) == [.done("エー"), .done("ビー")])
    }

    @Test("押し出された後に届いた訳はどこにも付かない")
    func dropsTranslationForEvictedSentence() throws {
        var board = SubtitleBoard()
        let a = try #require(board.apply(.finalized("A.")).first)
        board.apply(.finalized("B."))
        board.apply(.finalized("C."))
        let before = board
        board.attach(.done("エー"), to: a.id)
        #expect(board == before)
        #expect(!board.history.contains { $0.translation == .done("エー") })
    }

    @Test("翻訳の失敗は failed になり、続く文には影響しない")
    func failureIsIsolated() throws {
        var board = SubtitleBoard()
        let a = try #require(board.apply(.finalized("A.")).first)
        let b = try #require(board.apply(.finalized("B.")).first)
        board.attach(.failed, to: a.id)
        board.attach(.done("ビー"), to: b.id)
        #expect(board.history.map(\.translation) == [.failed, .done("ビー")])
    }

    @Test("reset 後も文の ID は続きから振られ、前のセッションの訳は新しい文に付かない")
    func idsContinueAcrossReset() throws {
        var board = SubtitleBoard()
        let old = try #require(board.apply(.finalized("Old.")).first)
        board.reset(translatesSentences: true)
        let new = try #require(board.apply(.finalized("New.")).first)
        #expect(new.id > old.id)
        board.attach(.done("古い"), to: old.id)
        #expect(board.history.map(\.translation) == [.pending])
    }
}
