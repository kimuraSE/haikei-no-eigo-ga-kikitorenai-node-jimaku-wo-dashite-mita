import Foundation

/// 確定した文の識別子。セッションをまたいでも単調に増える。
public struct SentenceID: Hashable, Comparable, Sendable, CustomStringConvertible {
    public let rawValue: Int

    public init(_ rawValue: Int) {
        self.rawValue = rawValue
    }

    public static func < (lhs: SentenceID, rhs: SentenceID) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var description: String { "S\(rawValue)" }
}

/// 1文の翻訳の状態。
public enum TranslationState: Sendable, Equatable {
    /// 翻訳しない（翻訳モデルを準備しなかった場合など）。
    case notRequested
    /// 翻訳中。
    case pending
    /// 翻訳済み。
    case done(String)
    /// 翻訳に失敗した。訳の位置は空にする。
    case failed
}

/// 確定した英文と、その翻訳。
public struct Sentence: Identifiable, Sendable, Equatable {
    public let id: SentenceID
    public let english: String
    public var translation: TranslationState

    public init(id: SentenceID, english: String, translation: TranslationState) {
        self.id = id
        self.english = english
        self.translation = translation
    }
}
