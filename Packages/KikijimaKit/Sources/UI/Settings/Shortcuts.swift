import KeyboardShortcuts
import Presentation

extension KeyboardShortcuts.Name {
    /// 日本語訳の表示/非表示（既定 ⌥⌘J）。
    static let toggleJapanese = Self("toggleJapanese", default: .init(.j, modifiers: [.option, .command]))
}

/// グローバルショートカットを登録する（タスク 7.4 / design D10）。
/// 押されたら Presentation のコマンドを呼ぶ。ショートカットの保存は KeyboardShortcuts に任せる。
@MainActor
public enum ShortcutBindings {
    public static func register(commands: CaptionCommands) {
        KeyboardShortcuts.onKeyDown(for: .toggleJapanese) {
            commands.toggleJapanese()
        }
    }
}
