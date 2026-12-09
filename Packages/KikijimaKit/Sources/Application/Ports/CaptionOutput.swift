import Domain

/// ユースケースから表示側へ結果を渡す出力 Port。Presenter が実装する。
@MainActor
public protocol CaptionOutput: AnyObject {
    func present(board: SubtitleBoard)
    func present(state: SessionState)
    func present(settings: AppSettings)
}

/// ユーザーに同意を求める Port。Presenter が実装する。
@MainActor
public protocol UserConsent: AnyObject {
    /// 言語モデルのダウンロードに同意するかを尋ねる。
    func confirmDownload(of kind: AssetKind) async -> Bool
}
