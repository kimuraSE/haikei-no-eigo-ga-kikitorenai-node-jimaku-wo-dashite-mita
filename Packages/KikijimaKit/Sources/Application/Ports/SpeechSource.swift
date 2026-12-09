import Domain

/// 「アプリの音を文字にして流す」Port（design D2）。
/// 音声の取得と認識は実装側（Infrastructure）の中で組み合わせ、内側には文字の出来事だけを渡す。
public protocol SpeechSource: Sendable {
    /// 対象アプリの音声を文字に起こした出来事を流す。
    ///
    /// 失敗や対象アプリの終了は `CaptionError` でストリームを終える。
    /// 購読側のタスクがキャンセルされたら、実装は音声の取得と認識を後始末しなければならない。
    func transcripts(of app: AudioApp) -> AsyncThrowingStream<TranscriptEvent, any Error>
}
