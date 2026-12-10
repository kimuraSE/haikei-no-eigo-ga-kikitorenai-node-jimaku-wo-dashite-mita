import Foundation
import Observation

/// 字幕オーバーレイの表示内容。
@MainActor
@Observable
public final class SubtitleViewModel {
    public struct Line: Identifiable, Equatable, Sendable {
        public enum Kind: Sendable, Equatable {
            /// 確定した英文。
            case english
            /// 日本語訳。
            case japanese
            /// 翻訳中の印。
            case translating
            /// 認識途中の英文。
            case volatile
            /// 文がまだ届いていないときの待機中の表示。
            case waiting
        }

        public let id: String
        public let text: String
        public let kind: Kind
        /// 新しい文ほど目立たせる（最新の確定文と認識途中の文）。
        public let isEmphasized: Bool
    }

    /// 上から順に表示する行。
    public internal(set) var lines: [Line] = []
    /// オーバーレイを表示するか（準備中・実行中だけ）。
    public internal(set) var isVisible = false
    /// 保存されている位置（未保存なら nil）。
    public internal(set) var savedPosition: OverlayPosition?

    public init() {}
}
