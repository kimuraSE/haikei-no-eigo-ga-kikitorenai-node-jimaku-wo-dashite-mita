## Why

字幕の枠には「ロック」があり、ロック中は位置が固定されてクリックが背後のウィンドウへ通り、ロックしていない間は停止中でも見本入りの枠が出続ける。1つのスイッチがクリック透過・位置の固定・枠の表示条件を兼ねているため分かりにくく、ロックして開始すると文字が届くまで何も表示されず、字幕が出ていないように見える混乱も起きた。背後をクリックするためのロックはやめ、字幕はいつでもドラッグで好きな位置に置けるだけにする。

## What Changes

- **BREAKING** 字幕のロックとクリック透過をなくす。字幕の上のクリック・ドラッグは常に字幕が受け取り、字幕が操作したい場所に重なったら、ユーザーが字幕をドラッグしてどかす。
- 字幕は表示中いつでもドラッグで動かせる。「編集モード」と、その見た目（破線の枠と操作のヒント）をなくす。
- 字幕の枠は、字幕の実行中（準備中を含む）だけ表示する。文字がまだないときは待機中であることを示す表示を出し、その状態でもドラッグで動かせる。停止中は何も表示しない（停止中の見本の文はなくす）。
- **BREAKING** ロックの切り替え（メニューの「字幕をロック」、グローバルショートカット ⌥⌘L、設定画面のロック用ショートカット）をなくす。
- 保存する設定からロック状態を外す。位置の保存と復元はこれまでどおり行う。以前の保存データにロック状態が残っていても無視する。

## Capabilities

### New Capabilities

（なし）

### Modified Capabilities

- `subtitle-overlay`: ドラッグの要件を「編集モードでは」から「表示中はいつでも」に改める。クリック透過の要件を削除する。位置の保存からロック状態を外す。字幕の枠を実行中だけ表示する要件を加える。
- `caption-controls`: メニューの操作とショートカットからロックを外し、ロック切り替えの要件を削除する。

## Impact

- コード: Domain（`AppSettings`）、Application（`Preferences` の ToggleLock と、ロック中の移動無視）、Presentation（`CaptionPresenter`・`SubtitleViewModel`・`MenuViewModel`・`CaptionCommands`）、UI（`SubtitleView`・`OverlayController`・`MenuBarContent`・`Shortcuts`・`SettingsView`）。
- テスト: ロックを前提にしたテスト（Domain・Application・Presentation・Infrastructure）を改める。
- 保存データ: `app.kikijima.settings` の形が変わる（ロック状態がなくなる）。古いデータは読み込める。
- 仕様の目的文: `subtitle-overlay` の「作業の操作は一切邪魔しない」と `caption-controls` の「ロックを切り替えられる」は、アーカイブ時にメイン仕様で直す。
