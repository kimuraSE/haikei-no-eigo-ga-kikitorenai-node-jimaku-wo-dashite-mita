import Testing
@testable import Domain

@Suite("OverlayPlacement: 位置の復元")
struct OverlayPlacementTests {
    let main = ScreenRect(x: 0, y: 0, width: 1440, height: 900)
    let external = ScreenRect(x: 1440, y: 0, width: 1920, height: 1080)
    let size = ScreenSize(width: 860, height: 180)

    @Test("初回起動（保存位置なし）はメイン画面の下端中央")
    func firstLaunch() {
        let origin = OverlayPlacement.resolve(savedOrigin: nil, overlaySize: size, screens: [main], mainScreen: main)
        #expect(origin == ScreenPoint(x: 720 - 430, y: OverlayPlacement.bottomMargin))
    }

    @Test("画面に収まる保存位置はそのまま使う")
    func keepsValidOrigin() {
        let saved = ScreenPoint(x: 20, y: 700)
        #expect(OverlayPlacement.resolve(savedOrigin: saved, overlaySize: size, screens: [main], mainScreen: main) == saved)
    }

    @Test("保存位置の画面（外部ディスプレイ）がなくなったらメイン画面の下端中央")
    func fallsBackWhenScreenRemoved() {
        let savedOnExternal = ScreenPoint(x: 2000, y: 400)
        #expect(OverlayPlacement.resolve(savedOrigin: savedOnExternal, overlaySize: size, screens: [main, external], mainScreen: main) == savedOnExternal)
        let origin = OverlayPlacement.resolve(savedOrigin: savedOnExternal, overlaySize: size, screens: [main], mainScreen: main)
        #expect(origin == OverlayPlacement.defaultOrigin(overlaySize: size, mainScreen: main))
    }

    @Test("少しはみ出しているだけなら戻さないが、大半が画面外なら戻す")
    func partialOverlap() {
        let slightlyOff = ScreenPoint(x: 1440 - 700, y: 100)   // 幅860のうち700が画面内
        #expect(OverlayPlacement.resolve(savedOrigin: slightlyOff, overlaySize: size, screens: [main], mainScreen: main) == slightlyOff)
        let mostlyOff = ScreenPoint(x: 1440 - 200, y: 100)     // 200だけ画面内
        #expect(OverlayPlacement.resolve(savedOrigin: mostlyOff, overlaySize: size, screens: [main], mainScreen: main)
            == OverlayPlacement.defaultOrigin(overlaySize: size, mainScreen: main))
    }
}
