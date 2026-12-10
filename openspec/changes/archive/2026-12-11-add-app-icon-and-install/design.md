## Context

- Xcode プロジェクトはアプリターゲットだけの薄い構成で、`App/` はフォルダ同期（`PBXFileSystemSynchronizedRootGroup`）で取り込まれている。アセットカタログはまだなく、アプリのアイコン名のビルド設定もない。
- `LSUIElement = YES` のメニューバー常駐アプリなので、起動中も Dock にアイコンは出ない。
- 署名は既定が ad-hoc（`Config/Kikijima.xcconfig`）で、git 管理外の `Config/Local.xcconfig` で自分の証明書に上書きできる。ad-hoc はビルドのたびに署名が変わり、録音の許可が外れる。
- アイコンの元画像は gflow-cli（Nano Banana 2.1）で生成した 4 案のうち、案 1（線で描いた耳と 2 本の字幕の線、藍から青緑のグラデーション、1024×1024 の JPEG、全面を絵で埋めた正方形）を採用した。

## Goals / Non-Goals

**Goals:**
- 元画像から、macOS のアイコンの形（角丸の四角）に整えた全サイズのアイコンを、1 つのコマンドで作り直せるようにする。
- 1 つのコマンドで Release ビルドから `/Applications` への置き換えまで行う。

**Non-Goals:**
- Icon Composer の `.icon`（macOS 26 の Liquid Glass のレイヤー付きアイコン）。下の「Risks」で必要になった場合だけ切り替える。
- ログイン時の自動起動、Homebrew tap、公証、DMG での配布。
- メニューバーのアイコンの変更。

## Decisions

### D1. 元画像をリポジトリに置き、アイコンはスクリプトで書き出す
元画像を `Design/AppIcon/source.jpg` に置き、`scripts/make-app-icon.swift` で `App/Assets.xcassets/AppIcon.appiconset` の全サイズ（16・32・128・256・512 の @1x と @2x）と `Contents.json` を書き出す。書き出した PNG もコミットし、ビルドにスクリプトを要らないようにする。

- 生成画像は全面が絵の正方形なので、スクリプトで macOS のアイコンの形に整える。1024 のキャンバスの中央に 824×824 の角丸の四角（超楕円）で切り抜き、周りは透明にして、控えめな影を付ける（macOS のアイコンの標準的な余白と形）。
- スクリプトは Swift（AppKit / CoreGraphics）で書く。プロジェクトが Swift だけで完結しており、Python の画像ライブラリなどの追加の依存を持ち込まないため。`swift scripts/make-app-icon.swift` で実行できる。
- 代替案: Xcode 上で手作業で画像を入れる → 作り直せないので採らない。ビルド時に毎回生成する → ビルドが重くなり、利点がないので採らない。

### D2. アプリのアイコン名をビルド設定で指定する
`App/Assets.xcassets` を `App/` に置けばフォルダ同期で自動的にリソースに入る。加えて、Debug と Release の両方に `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon` を設定する。ビルドしたアプリの `Info.plist` に `CFBundleIconName` が入り、`Assets.car` が含まれることで確かめる。

### D3. インストールは `scripts/install.sh` で行う
次の順に処理する。

1. `xcodebuild -configuration Release -destination generic/platform=macOS -derivedDataPath build/DerivedData build` でビルドする（署名は既存の xcconfig の設定に従う。Apple シリコンと Intel の両方を含む）。
2. ビルドしたアプリの署名を `codesign -dv` で調べ、ad-hoc なら警告を出す。警告には、入れ直すたびに録音の許可が外れることと、`Config/Local.xcconfig` で自分の証明書を指定する方法を載せる。インストールは止めない。
3. Kikijima が起動していれば `pkill -TERM` で終了させ、最大 5 秒待つ。終わらなければ強制終了する。`osascript` で終了を頼む方法は、端末に「オートメーション」の許可を求める可能性があり、起動していないと逆に起動してしまうので採らない。
4. `/Applications/Kikijima.app` を削除し、`ditto` で新しいものをコピーする。
5. 入れた場所と、Launchpad などからクリックで起動できることを表示する。起動はしない（クリックでの起動を使ってもらうため）。

- 管理者ユーザーなら `/Applications` に `sudo` なしで書ける。書けないときはエラーで止める。
- 代替案: `~/Applications` に入れる → Launchpad に出るが、一般的な置き場所でないので採らない。Xcode の Archive → Export → 手作業が増えるので採らない。

### D4. 2 重起動はシステムに任せる
同じバンドルのアプリを起動中にもう一度クリックすると、macOS は既存のものを前面に出すだけで 2 つ目を起動しない。そのためアプリ側の処理は追加しない（仕様の「起動中にもう一度クリックする」は実機で確かめる）。

## Risks / Trade-offs

- [macOS 26 は、形が規定に合わないアイコンを灰色の台に載せて縮めて表示することがある] → まずアセットカタログの画像（D1 の形）で実機を確かめる。台に載った場合は、Icon Composer で `.icon` を作って置き換える（そのときは tasks を更新する）。
- [案 1 は線が細く、32 px 以下で記号のように見えやすい] → 実機の Finder のリスト表示と Spotlight で見え方を確かめる。見分けにくければ、書き出し時に耳の部分を少し大きく切り出すなど、スクリプト側で調整する。
- [開発用のビルド（`build/DerivedData/.../Debug/Kikijima.app`）も同じバンドル ID なので、Spotlight の候補に両方が出ることがある] → 起動するのは `/Applications` の方で、開発用は今までどおり `open` で使う。気になる場合は開発用を削除すればよい（実害はない）。
- [ad-hoc 署名のまま入れると、入れ直すたびに録音の許可が外れる] → インストール時に警告を出す（D3）。
- [置き場所が変わると、一度だけ録音の許可を求め直されるかもしれない] → 自分の証明書で署名していれば許可はバンドル ID と署名に結び付くので、変わらない見込み。実機で確かめる。

## Migration Plan

初めての導入は `scripts/install.sh` を実行するだけ。元に戻すときは `/Applications/Kikijima.app` を削除する（設定は UserDefaults に残り、入れ直すと引き継がれる）。

## 元画像の生成条件（作り直すとき用）

gflow-cli の `gflow_generate_image`、モデル `nano2`、縦横比 1:1、4 枚。プロンプトの要点は次のとおり。全面を背景で埋める（角丸・枠なし）。左にシンプルな幾何学的な耳、右に上が長い 2 本の角丸の字幕の線を置く。藍から青緑の斜めのグラデーションで、図形は白と淡いシアン。macOS 26 風の控えめな立体感。文字は入れない。
