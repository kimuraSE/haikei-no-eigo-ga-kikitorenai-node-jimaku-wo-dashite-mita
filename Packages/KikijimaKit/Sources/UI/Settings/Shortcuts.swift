import KeyboardShortcuts
import Presentation

extension KeyboardShortcuts.Name {
    /// 日本語訳の表示/非表示（既定 ⌥⌘J）。
    static let toggleJapanese = Self("toggleJapanese", default: .init(.j, modifiers: [.option, .command]))
    /// 字幕のロック/ロック解除（既定 ⌥⌘L）。
    static let toggleLock = Self("toggleLock", default: .init(.l, modifiers: [.option, .command]))
}

/// グローバルショートカットを登録する（タスク 7.4 / design D10）。
/// 押されたら Presentation のコマンドを呼ぶ。ショートカットの保存は KeyboardShortcuts に任せる。
@MainActor
public enum ShortcutBindings {
    public static func register(commands: CaptionCommands) {
        KeyboardShortcuts.onKeyDown(for: .toggleJapanese) {
            commands.toggleJapanese()
        }
        KeyboardShortcuts.onKeyDown(for: .toggleLock) {
            commands.toggleLock()
        }
    }

    /// ロック切替のショートカットの表示（例: "⌥⌘L"）。解除されていれば nil。
    static var toggleLockDescription: String? {
        KeyboardShortcuts.getShortcut(for: .toggleLock)?.description
    }
}
