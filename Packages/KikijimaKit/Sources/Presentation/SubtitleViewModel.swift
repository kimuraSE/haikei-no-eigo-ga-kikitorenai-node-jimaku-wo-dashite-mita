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
            /// 編集モードで位置合わせ用に出す見本。
            case sample
        }

        public let id: String
        public let text: String
        public let kind: Kind
        /// 新しい文ほど目立たせる（最新の確定文と認識途中の文）。
        public let isEmphasized: Bool
    }

    /// 上から順に表示する行。
    public internal(set) var lines: [Line] = []
    /// ロック中（クリック透過）か。
    public internal(set) var isLocked = false
    /// オーバーレイを表示するか（実行中、または編集モード）。
    public internal(set) var isVisible = true
    /// 保存されている位置（未保存なら nil）。
    public internal(set) var savedPosition: OverlayPosition?

    public init() {}
}
