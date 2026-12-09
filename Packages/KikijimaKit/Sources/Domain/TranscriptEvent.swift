import Foundation

/// 音声認識から届く出来事。内側の層は音声そのものではなく、これだけを扱う（design D2）。
public enum TranscriptEvent: Sendable, Equatable {
    /// 認識途中の文。直前の volatile を置き換える。
    case volatile(String)
    /// 確定した文。以後変わらない。
    case finalized(String)
}
