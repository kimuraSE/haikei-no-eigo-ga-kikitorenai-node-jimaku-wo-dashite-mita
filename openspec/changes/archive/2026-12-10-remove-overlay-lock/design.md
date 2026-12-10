## Context

動機は proposal.md の Why を参照。

現状（アーカイブ済み `2026-12-09-add-live-subtitle-overlay` の design D9〜D11）:

- `AppSettings.isLocked`（Domain）を保存し、`Preferences.toggleLock` で切り替える。`Preferences.moveOverlay` はロック中の移動を無視する。
- `CaptionPresenter` は `isVisible = 実行中 || !isLocked` とし、ロックしていない停止中は見本の文（`Line.Kind.sample`）を出す。
- `OverlayController` はロック中に `panel.ignoresMouseEvents = true`（クリック透過）にする。パネルは幅が画面の 60%、高さが 230pt 固定で、文字の背景は下寄せの角丸の箱だけに描く。箱の上の透明な部分は、ロック中は透過していたので問題にならなかった。
- `SubtitleView` は編集モードのとき破線の枠と「ドラッグで移動・⌥⌘L でロック」のヒントを描く。
- メニューの「字幕をロック」、グローバルショートカット `.toggleLock`（⌥⌘L）、設定画面のロック用 Recorder がある。

## Goals / Non-Goals

**Goals:**
- ロックに関わる状態・操作・表示を、各層からすべて取り除く。
- 見えている字幕の箱と、マウスを受け取る範囲を一致させる。
- 字幕の開始直後から、文字がなくても枠が見えてドラッグできるようにする。

**Non-Goals:**
- 字幕の大きさ（幅）を変えられるようにすること。
- 背後のウィンドウへクリックを通す別の手段（修飾キーを押している間だけ透過、など）。

## Decisions

### D1. ロックは各層から削除する（残して無効にはしない）

- Domain: `AppSettings.isLocked` を削除する。保存データは `Codable` の自動合成で読むので、古いデータに残った `isLocked` キーは読み込み時に無視され、移行処理は要らない。
- Application: `Preferences.toggleLock` を削除し、`moveOverlay` からロックの条件を外す（同じ位置なら保存しない条件は残す）。
- Presentation: `SubtitleViewModel.isLocked`・`MenuViewModel.isLocked`・`CaptionCommands.toggleLock` を削除する。
- UI: メニューの「字幕をロック」、`KeyboardShortcuts.Name.toggleLock` とその登録、設定画面のロック用 Recorder、`SubtitleView` の編集モードの枠とヒント、`ignoresMouseEvents` の切り替えを削除する。

**代替案:** 設定に残して常に「ロックしない」扱いにする。使われない状態がコードに残り、読み手を迷わせるので不採用。

### D2. 枠の表示は「実行中かどうか」だけで決め、文がないときは待機中の行を出す

- `CaptionPresenter` は `isVisible = !state.isIdle`（準備中・実行中）とする。
- 表示する行がないとき、準備中なら「字幕を準備しています…」、実行中なら「音声を待っています…」の1行を出す。行の種類は `Line.Kind.sample` を `Line.Kind.waiting` に置き換える（見本の文はなくなる）。
- 待機中の行も通常の字幕と同じ角丸の箱に入るので、開始した瞬間に箱が見え、そのままドラッグできる。破線の枠などの特別な見た目は使わない。

**代替案:** 停止中も枠を出し続ける（探索時の案B）。使っていない間も画面に残り邪魔になるので不採用。

### D3. パネルの高さを中身に合わせ、下端を固定する

- クリック透過をなくすと、高さ 230pt 固定のパネルでは、文字の箱の上にある透明な部分もクリックを受け取ってしまい、見えない領域が背後の操作を邪魔する。
- そこで、行が変わるたびに SwiftUI の中身の大きさ（`fittingSize`）に合わせてパネルの高さを変える。位置の基準は左下（`overlayOrigin`）なので、下端を固定したまま上に伸び縮みする。高さの上限はこれまでどおり 230pt とする。
- 保存位置の妥当性の判定（`OverlayPlacement` の 50% ルール）は、最大の大きさ（幅 × 230pt）で行う。
- 高さの変更はプログラムからの移動として扱い、位置の保存（`windowDidMove`）を起こさない。

**代替案:** 透明な部分のクリックを窓の透明度判定で通す。レイヤーを使うビューでは確実に効かないので不採用。

### D4. ドラッグは今の仕組みのまま常に有効にする

- `DraggableHostingView` の `mouseDown` → `performDrag` と、`.nonactivatingPanel` で `canBecomeKey == false` のパネルはそのまま使う。ロックの条件がなくなるだけで、ドラッグしても作業中のアプリのフォーカスは奪わない。

## Risks / Trade-offs

- [字幕が作業したい場所に重なっていると、その部分をクリックできない] → 仕様で受け入れた振る舞い。箱は中身の大きさだけなので、重なる範囲は最小限になる。
- [字幕の更新のたびにパネルの高さが変わり、ちらつく] → 行数が変わったときだけ高さを変える（同じ高さなら何もしない）。目立つようなら、行数ごとの高さに丸める。
- [グローバルショートカット ⌥⌘L の登録が KeyboardShortcuts の保存領域に残る] → 名前の定義を消せば登録されないので動作に影響はない。保存値の掃除はしない。

## Migration Plan

保存データの移行は不要（D1）。ユーザーが ⌥⌘L を押しても何も起こらなくなる。変更を戻せば元の動作に戻る。
