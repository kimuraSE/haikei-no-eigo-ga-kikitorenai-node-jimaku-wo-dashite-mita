import Domain

/// Port の実装が投げる、字幕の続行に関わるエラー。
public enum CaptionError: Error, Sendable, Equatable {
    /// 他のアプリの音声を取得する許可（オーディオ録音）がない。
    case permissionDenied
    /// 対象アプリが音声を出していない（取得できるプロセスがない）。
    case sourceAppNotPlaying
    /// 対象アプリが終了した。
    case sourceAppTerminated
    /// 音声の取得や認識が続けられなくなった。
    case failed(String)
}

/// 字幕が止まった理由。
public enum StopReason: Sendable, Equatable {
    case permissionDenied
    case sourceAppNotPlaying
    case sourceAppTerminated
    /// 音声の入力が終わった（取得側がストリームを閉じた）。
    case sourceEnded
    /// 音声認識モデルのダウンロードを断られた。
    case speechModelDeclined
    /// この Mac では英語の音声認識が使えない。
    case speechUnsupported
    case failed(String)

    init(_ error: CaptionError) {
        switch error {
        case .permissionDenied: self = .permissionDenied
        case .sourceAppNotPlaying: self = .sourceAppNotPlaying
        case .sourceAppTerminated: self = .sourceAppTerminated
        case .failed(let message): self = .failed(message)
        }
    }
}

/// 字幕セッションの状態。
public enum SessionState: Sendable, Equatable {
    /// 待機中。直前に止まった理由があれば持つ（ユーザーが止めた場合は nil）。
    case idle(lastStop: StopReason?)
    /// 言語モデルの確認・準備中。
    case preparing(AudioApp)
    /// 字幕を実行中。
    case running(AudioApp)

    public var isIdle: Bool {
        if case .idle = self { return true }
        return false
    }
}
