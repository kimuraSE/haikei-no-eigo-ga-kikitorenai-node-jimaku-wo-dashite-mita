/// 端末内の言語モデルの種類。
public enum AssetKind: Sendable, Hashable {
    /// 英語の音声認識モデル。
    case speech
    /// 英語→日本語の翻訳モデル。
    case translation
}

/// 言語モデルの状態。
public enum AssetAvailability: Sendable, Equatable {
    case installed
    case needsDownload
    case unsupported
}

/// 言語モデルの有無を調べ、準備する Port。
public protocol LanguageAssets: Sendable {
    func availability(of kind: AssetKind) async -> AssetAvailability
    func prepare(_ kind: AssetKind) async throws
}
