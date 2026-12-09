import Foundation

/// 字幕として画面に出す内容のすべて（design D4）。
///
/// 日本語を表示するかどうかは表示側の設定（`AppSettings.showsJapanese`）で決め、
/// この型は持たない。非表示の間も翻訳は続けるため、ここでは常に訳を保持する。
public struct SubtitleBoard: Sendable, Equatable {
    /// 表示に残す確定文の最大数。
    public static let historyLimit = 2

    /// 確定した文。古いものが先頭、新しいものが末尾。最大 `historyLimit` 件。
    public private(set) var history: [Sentence] = []
    /// 認識途中の行。
    public private(set) var volatileText: String = ""
    /// 確定した文を翻訳するかどうか。
    public private(set) var translatesSentences: Bool

    private var nextID: Int

    public init(translatesSentences: Bool = true, firstID: Int = 0) {
        self.translatesSentences = translatesSentences
        self.nextID = firstID
    }

    /// 新しいセッションのために表示を空にする。文の ID は続きから振る
    /// （前のセッションの訳が遅れて届いても、新しい文に誤って付かないようにするため）。
    public mutating func reset(translatesSentences: Bool) {
        history = []
        volatileText = ""
        self.translatesSentences = translatesSentences
    }

    /// 認識結果を反映する。確定で新たに表示に加わった文を返す（翻訳の依頼に使う）。
    @discardableResult
    public mutating func apply(_ event: TranscriptEvent) -> [Sentence] {
        switch event {
        case .volatile(let text):
            volatileText = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return []

        case .finalized(let text):
            volatileText = ""
            let initialState: TranslationState = translatesSentences ? .pending : .notRequested
            let added = SentenceSplitter.split(text).map { english in
                defer { nextID += 1 }
                return Sentence(id: SentenceID(nextID), english: english, translation: initialState)
            }
            history.append(contentsOf: added)
            if history.count > Self.historyLimit {
                history.removeFirst(history.count - Self.historyLimit)
            }
            let visibleIDs = Set(history.map(\.id))
            return added.filter { visibleIDs.contains($0.id) }
        }
    }

    /// 翻訳結果を対応する文に付ける。その文がもう表示に残っていなければ何もしない。
    public mutating func attach(_ translation: TranslationState, to id: SentenceID) {
        guard let index = history.firstIndex(where: { $0.id == id }) else { return }
        history[index].translation = translation
    }
}
