import Foundation

/// 字幕の置き場所を決める規則（design D9 / spec: 位置とロック状態を保存して復元する）。
/// 座標系は macOS の画面座標（左下原点）。
public enum OverlayPlacement {
    /// 画面の下端からの余白。
    public static let bottomMargin: Double = 48

    /// 保存された位置が使えればそれを、使えなければメイン画面の下端中央を返す。
    ///
    /// - Parameters:
    ///   - savedOrigin: 保存された字幕の左下の位置。
    ///   - overlaySize: 字幕の大きさ。
    ///   - screens: 接続中の各画面の可視領域。
    ///   - mainScreen: メイン画面の可視領域。
    /// - Returns: 字幕の左下の位置。
    ///
    /// 字幕の面積の半分以上がどれかの画面に入っていれば「収まる」とみなす。
    /// 画面端に少しはみ出して置いた字幕まで初期位置に戻さないため。
    public static func resolve(
        savedOrigin: ScreenPoint?,
        overlaySize: ScreenSize,
        screens: [ScreenRect],
        mainScreen: ScreenRect
    ) -> ScreenPoint {
        guard let savedOrigin else {
            return defaultOrigin(overlaySize: overlaySize, mainScreen: mainScreen)
        }
        let frame = ScreenRect(origin: savedOrigin, size: overlaySize)
        let fits = screens.contains { $0.overlapArea(with: frame) >= overlaySize.area / 2 }
        return fits ? savedOrigin : defaultOrigin(overlaySize: overlaySize, mainScreen: mainScreen)
    }

    /// メイン画面の下端中央。
    public static func defaultOrigin(overlaySize: ScreenSize, mainScreen: ScreenRect) -> ScreenPoint {
        ScreenPoint(
            x: mainScreen.midX - overlaySize.width / 2,
            y: mainScreen.minY + bottomMargin
        )
    }
}
