import KeyboardShortcuts
import SwiftUI

/// 設定画面。ショートカットの変更・解除ができる（spec: ショートカットを変更できる）。
public struct SettingsView: View {
    public init() {}

    public var body: some View {
        Form {
            Section {
                KeyboardShortcuts.Recorder("日本語訳の表示/非表示", name: .toggleJapanese)
                KeyboardShortcuts.Recorder("字幕のロック/ロック解除", name: .toggleLock)
            } header: {
                Text("ショートカット")
            } footer: {
                Text("他のアプリを使っている間も、字幕がロック中でも効きます。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
    }
}
