import Foundation

/// 保存して次回起動時に復元する設定（design D11）。
/// 音声や字幕の本文は含めない。
public struct AppSettings: Sendable, Equatable, Codable {
    /// 字幕の左下の位置（画面座標）。`nil` はまだ置いたことがないことを表す。
    public var overlayOrigin: ScreenPoint?
    /// 日本語訳を表示するか。
    public var showsJapanese: Bool
    /// 字幕の対象アプリ。
    public var targetApp: AudioApp?

    public init(
        overlayOrigin: ScreenPoint? = nil,
        showsJapanese: Bool = true,
        targetApp: AudioApp? = nil
    ) {
        self.overlayOrigin = overlayOrigin
        self.showsJapanese = showsJapanese
        self.targetApp = targetApp
    }

    public static let `default` = AppSettings()
}
