import AppKit
import KeyboardShortcuts
import Presentation
import SwiftUI

/// メニューバーのメニュー（タスク 7.3 / spec: メニューバーから操作できる）。
public struct MenuBarContent: View {
    let menu: MenuViewModel
    let commands: CaptionCommands

    public init(menu: MenuViewModel, commands: CaptionCommands) {
        self.menu = menu
        self.commands = commands
    }

    public var body: some View {
        if let status = menu.statusText {
            Text(status)
        }
        Button(menu.startStopTitle) {
            Task { await commands.startOrStop() }
        }
        .disabled(!menu.canStartOrStop)

        if menu.needsPermissionGuide {
            Button("システム設定で許可する…") {
                NSWorkspace.shared.open(CaptionPresenter.audioCaptureSettingsURL)
            }
        }

        Divider()

        Menu("対象アプリ: \(menu.targetAppName ?? "未選択")") {
            if menu.apps.isEmpty {
                Text("音声を再生中のアプリがありません")
            }
            ForEach(menu.apps) { app in
                Toggle(app.name, isOn: Binding(
                    get: { app.isSelected },
                    set: { _ in commands.selectApp(id: app.id) }
                ))
            }
            Divider()
            Button("一覧を更新") {
                Task { await commands.refreshApps() }
            }
        }

        Toggle("日本語訳を表示", isOn: Binding(
            get: { menu.showsJapanese },
            set: { _ in commands.toggleJapanese() }
        ))
        .globalKeyboardShortcut(.toggleJapanese)

        Toggle("字幕をロック", isOn: Binding(
            get: { menu.isLocked },
            set: { _ in commands.toggleLock() }
        ))
        .globalKeyboardShortcut(.toggleLock)

        Divider()

        SettingsLink {
            Text("設定…")
        }
        .keyboardShortcut(",", modifiers: .command)

        Button("Kikijima を終了") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q", modifiers: .command)
    }
}

/// メニューバーのアイコン。実行中は塗りつぶしのアイコンにする。
public struct MenuBarIcon: View {
    let menu: MenuViewModel

    public init(menu: MenuViewModel) {
        self.menu = menu
    }

    public var body: some View {
        Image(systemName: menu.menuBarSymbol)
    }
}
