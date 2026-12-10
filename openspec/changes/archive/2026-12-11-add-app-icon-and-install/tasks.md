## 1. アイコン

- [x] 1.1 採用した元画像（`~/Downloads/gflow-cli/images/2026-12-11/931e3d0b-535a-435c-8d36-b3175569aa80_1.jpg`）を `Design/AppIcon/source.jpg` にコピーし、`sips -g pixelWidth -g pixelHeight` で 1024×1024 であることを確かめる
- [x] 1.2 `scripts/make-app-icon.swift` を作る。元画像を 1024 のキャンバスの中央 824×824 の角丸の四角で切り抜き、控えめな影を付けて、`App/Assets.xcassets/AppIcon.appiconset` に 16〜512 の @1x・@2x（10 枚）と `Contents.json` を書き出す。`App/Assets.xcassets/Contents.json` も置く。`swift scripts/make-app-icon.swift` を実行して 10 枚が正しい寸法で出ることを `sips` で確かめ、1024 の画像を目で見て角が透明であることを確かめる
- [x] 1.3 Xcode プロジェクトの Debug と Release に `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon` を設定する。`xcodebuild` でビルドが通り、できたアプリの `Info.plist` に `CFBundleIconName = AppIcon` があり、`Contents/Resources/Assets.car` が含まれることを確かめる

## 2. インストール

- [x] 2.1 `scripts/install.sh` を作る（Release でビルド → ad-hoc 署名なら警告 → 起動中なら終了 → `/Applications/Kikijima.app` を置き換え → 入れた場所と起動方法を表示）。実行して `/Applications/Kikijima.app` ができ、`codesign -dv` の署名がビルドしたものと一致することを確かめる。Kikijima を起動したまま再実行して、終了してから置き換わることも確かめる
- [x] 2.2 AGENTS.md の「ビルド・実行」に、アイコンの書き出し（`swift scripts/make-app-icon.swift`）とインストール（`./scripts/install.sh`）の手順を加え、内容が実際のコマンドと合っていることを確かめる。`swift test` と `./scripts/check-imports.sh` が通ることも確かめる

## 3. 結合確認（実機）

- [x] 3.1 Finder の「アプリケーション」、Launchpad、Spotlight で Kikijima が固有のアイコンで表示され、灰色の台に載っていないこと、Finder のリスト表示など小さいサイズでも見分けられることを確かめる。メニューバーのアイコンは変わっていないことも確かめる
- [x] 3.2 Launchpad などからアイコンをクリックして起動し、メニューバーに常駐して字幕を開始できること、起動中にもう一度クリックしても 2 つ目が起動しないこと、入れ直した後も録音の許可を求められないことを確かめる
