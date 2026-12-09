import Foundation
import Application
import Domain

/// UI（メニュー・ショートカット・オーバーレイ）からの操作を受けて、ユースケースを呼ぶコントローラ。
@MainActor
public final class CaptionCommands {
    private let session: CaptionSession
    private let preferences: Preferences
    private let listAudioApps: ListAudioApps
    private let presenter: CaptionPresenter

    public init(
        session: CaptionSession,
        preferences: Preferences,
        listAudioApps: ListAudioApps,
        presenter: CaptionPresenter
    ) {
        self.session = session
        self.preferences = preferences
        self.listAudioApps = listAudioApps
        self.presenter = presenter
    }

    /// 起動時に保存された設定と状態を表示に反映する。
    public func restore() {
        preferences.publish()
        session.publish()
    }

    /// 字幕の開始/停止を切り替える。
    public func startOrStop() async {
        switch session.state {
        case .idle:
            await session.start()
        case .running:
            session.stop()
        case .preparing:
            break
        }
    }

    public func toggleJapanese() {
        preferences.toggleJapanese()
    }

    public func toggleLock() {
        preferences.toggleLock()
    }

    public func moveOverlay(to position: OverlayPosition) {
        preferences.moveOverlay(to: ScreenPoint(x: position.x, y: position.y))
    }

    /// 選択肢の ID（バンドル ID）で対象アプリを選ぶ。実行中なら止めてから切り替える。
    public func selectApp(id: String) {
        guard let choice = presenter.menu.apps.first(where: { $0.id == id }) else { return }
        if !session.state.isIdle {
            session.stop()
        }
        preferences.selectAudioApp(AudioApp(bundleID: choice.id, name: choice.name))
    }

    /// 対象アプリの一覧を取り直す。
    public func refreshApps() async {
        presenter.present(apps: await listAudioApps())
    }

    /// 保存された位置と接続中の画面から、字幕を置く位置を決める。
    public func resolveOverlayPosition(
        overlaySize: (width: Double, height: Double),
        screens: [OverlayRect],
        mainScreen: OverlayRect
    ) -> OverlayPosition {
        let point = OverlayPlacement.resolve(
            savedOrigin: preferences.settings.overlayOrigin,
            overlaySize: ScreenSize(width: overlaySize.width, height: overlaySize.height),
            screens: screens.map(Self.screenRect),
            mainScreen: Self.screenRect(mainScreen)
        )
        return OverlayPosition(x: point.x, y: point.y)
    }

    private static func screenRect(_ rect: OverlayRect) -> ScreenRect {
        ScreenRect(x: rect.x, y: rect.y, width: rect.width, height: rect.height)
    }
}
