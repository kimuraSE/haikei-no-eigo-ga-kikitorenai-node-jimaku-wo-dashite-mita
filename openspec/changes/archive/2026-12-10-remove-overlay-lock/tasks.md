## 1. Domain と Application からロックを外す

- [x] 1.1 `AppSettings.isLocked` を削除し（design D1）、`AppSettingsTests` の既定値・往復のテストを直す。古い保存データ（`isLocked` を含む JSON）を読み込めるテストを `UserDefaultsSettingsStoreTests` に加え、`swift test --filter DomainTests` と `swift test --filter InfrastructureTests` が通ることを確かめる
- [x] 1.2 `Preferences.toggleLock` を削除し、`moveOverlay` からロックの条件を外す。`PreferencesTests` の ToggleLock のテストを削除し、「MoveOverlay は位置を保存する」をロックなしで直して `swift test --filter ApplicationTests` が通ることを確かめる

## 2. Presentation の表示条件と待機中の行

- [x] 2.1 `SubtitleViewModel.isLocked`・`MenuViewModel.isLocked`・`CaptionCommands.toggleLock` を削除する（design D1）
- [x] 2.2 `CaptionPresenter` の表示条件を「準備中・実行中だけ表示」にし、行がないときは準備中なら「字幕を準備しています…」、実行中なら「音声を待っています…」を出す。`Line.Kind.sample` と見本の文を `Line.Kind.waiting` に置き換える（design D2）
- [x] 2.3 `CaptionPresenterTests` の見本・表示条件・ロック状態・メニュー状態のテストを、停止中は非表示／準備中と実行中は表示／行がないときの待機中の行／保存位置の受け渡し／日本語の状態に改め、`swift test --filter PresentationTests` が通ることを確かめる

## 3. UI からロックを外し、パネルを中身に合わせる

- [x] 3.1 メニューの「字幕をロック」、`KeyboardShortcuts.Name.toggleLock` とその登録、設定画面のロック用 Recorder を削除する。`SubtitleView` から編集モードの枠とヒントを削除し、待機中の行の見た目を決める
- [x] 3.2 `OverlayController` から `ignoresMouseEvents` の切り替えを削除し、行が変わるたびにパネルの高さを中身に合わせる（下端固定、上限 230pt、同じ高さなら何もしない、位置の保存を起こさない。design D3）
- [x] 3.3 `swift test` と `./scripts/check-imports.sh` が通り、`xcodebuild` でアプリがビルドできることを確かめる。ソースとテストに `isLocked`・`toggleLock` が残っていないことを `grep` で確かめる

## 4. 結合確認

- [x] 4.1 アプリを起動し、停止中は字幕の枠が出ないこと、開始するとすぐ待機中の表示つきの枠が出てドラッグで動かせること、停止すると消えることを確かめる
- [x] 4.2 字幕の表示中にドラッグして動かし、作業中のアプリ（Orca）への文字入力が続けられること、再起動して開始すると同じ位置に出ることを確かめる
- [x] 4.3 字幕の箱の上の、何も描かれていない部分をクリックすると、背後のウィンドウに届くことを確かめる（design D3）
- [x] 4.4 メニューにロックの項目がなく、⌥⌘L を押しても何も起きないこと、⌥⌘J で日本語の表示が切り替わることを確かめる
