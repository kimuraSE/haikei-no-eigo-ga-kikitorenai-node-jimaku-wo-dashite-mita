import Foundation
import Observation

/// メニューバーのメニューの表示内容。
@MainActor
@Observable
public final class MenuViewModel {
    /// 開始/停止ボタンの文言。
    public internal(set) var startStopTitle = "字幕を開始"
    /// 開始/停止ボタンを押せるか。
    public internal(set) var canStartOrStop = false
    /// 実行中か（メニューバーのアイコンに使う）。
    public internal(set) var isRunning = false
    /// 状態の説明（実行中の対象や、止まった理由）。
    public internal(set) var statusText: String?
    /// 録音の許可がないため、システム設定への案内を出すべきか。
    public internal(set) var needsPermissionGuide = false
    public internal(set) var showsJapanese = true
    public internal(set) var isLocked = false
    /// 選択中の対象アプリ名。
    public internal(set) var targetAppName: String?
    /// 対象アプリの選択肢。
    public internal(set) var apps: [AppChoice] = []

    /// メニューバーのアイコン（SF Symbols 名）。
    public var menuBarSymbol: String {
        isRunning ? "captions.bubble.fill" : "captions.bubble"
    }

    public init() {}
}
