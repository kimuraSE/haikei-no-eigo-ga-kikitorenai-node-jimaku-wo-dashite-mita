# AGENTS.md

## プロジェクト概要
Kikijima（正式名: 背景の英語が聞き取れないので字幕を出してみた）。背面で再生中のアプリの英語音声を
端末内で文字起こし・翻訳し、最前面の字幕に英日二段で表示する macOS メニューバーアプリ。
Swift 6（strict concurrency）、macOS 26 以上、SwiftUI + AppKit。

## セットアップ
- Xcode 26 以上（macOS 26 SDK）。依存（KeyboardShortcuts）は SwiftPM が自動で解決する。
- 署名の既定は ad-hoc（`Config/Kikijima.xcconfig`）。自分の証明書で署名する場合だけ、
  git 管理外の `Config/Local.xcconfig` で `CODE_SIGN_IDENTITY` を上書きする。

## ビルド・実行
- パッケージ: `cd Packages/KikijimaKit && swift build`
- アプリ: `xcodebuild -project Kikijima.xcodeproj -scheme Kikijima -configuration Debug -derivedDataPath build/DerivedData build`
- 起動（開発用）: `open build/DerivedData/Build/Products/Debug/Kikijima.app`
- インストール: `./scripts/install.sh`（Release でビルドして `/Applications` に入れる。起動中なら終了してから
  置き換える）。以後は Launchpad などのアイコンから起動できる。
- アイコン: 元画像は `Design/AppIcon/source.jpg`。差し替えたら `swift scripts/make-app-icon.swift` で
  `App/Assets.xcassets/AppIcon.appiconset` を書き出し直す（書き出した PNG もコミットする）。

## リリース
- 配布は GitHub Releases の zip（公証なし）。`./scripts/release.sh` で、配布用の証明書で署名した zip を作り、
  `v<MARKETING_VERSION>` の Release を下書きで作る。`--no-upload` なら zip（`build/release/`）までで止まる。
  公開はユーザーが下書きを確かめてから行う。版を上げるときは Xcode の `MARKETING_VERSION` を変える。
- 配布用の証明書は、キーチェーンアクセスの証明書アシスタントで作る自己署名の「コード署名」証明書
  `Kikijima Release`。「デフォルトを無効化」を選び、有効期間を 7300 日にして、名前以外の欄は空にする（国は残ってよい）。
  別名なら `KIKIJIMA_RELEASE_IDENTITY` で渡す。
  証明書と秘密鍵はリポジトリの外に控えを取る（失うと、利用者は更新時に録音の許可を求め直される）。

## テスト・検査
- 全体: `cd Packages/KikijimaKit && swift test`（Swift Testing）
- 対象を絞る: `swift test --filter DomainTests`（ApplicationTests / PresentationTests / InfrastructureTests も同様）
- 層の import 検査: `./scripts/check-imports.sh`（リポジトリのルートで実行。内部で `swift build` も走る）

## アーキテクチャ
クリーンアーキテクチャ。層ごとに `Packages/KikijimaKit/Sources/` 配下の SwiftPM ターゲットに分ける。
- `Domain`: エンティティと純粋なルール。Foundation 以外を import しない
- `Application`: ユースケース（`UseCases/`）と Port（`Ports/`、protocol）。Domain にだけ依存
- `Presentation`: Presenter・ViewModel・`CaptionCommands`。UI に渡す型はこの層で定義する
- `Infrastructure`: Port の実装（Core Audio / Speech / Translation / UserDefaults）
- `UI`: SwiftUI ビュー、`NSPanel`、メニューバー、設定画面。Presentation にだけ依存
- `App/`: Composition Root（`AppContainer.swift`）。依存の組み立てだけを行い、ロジックを置かない

依存を追加・変更したら `Package.swift` の宣言を更新し、`./scripts/check-imports.sh` を通す。
音声バッファは Infrastructure の外に出さない。内側の層は `TranscriptEvent`（文字）だけを扱う。

## コードスタイル・規約
- ドキュメント、OpenSpec の成果物、コメント、ユーザーに見せる文言は日本語で書く。
- 新しいロジックは Domain / Application に置き、テストを書く。Infrastructure と UI は薄く保つ。

## 開発フロー
- 振る舞い（spec）が変わる変更は、OpenSpec の change として propose してから apply する。
  小さな修正やリファクタリングは直接行ってよい。手順は `openspec/` と `/opsx:*` コマンドに従う。
- `/opsx:archive` でアーカイブしたら、確認を待たずにコミットまで行う。実装・仕様の同期・
  アーカイブを 1 コミットにまとめる（push はしない）。
- 現在の仕様は `openspec/specs/` にある。

## セキュリティ・禁止事項
- `Config/Local.xcconfig` は読まない・コミットしない。証明書の ID やチーム ID をリポジトリに書かない。
- 配布物は配布用の証明書以外（開発用の証明書など）で署名しない。開発用の証明書の署名には本名とチーム ID が入る。
  リポジトリ・コミット・配布物に、開発者の本名とメールアドレスを入れない（コミットの作者は `kimuraSE`）。
- `.agents/` と `.claude/` は OpenSpec が生成したもの。手で編集しない。
- `openspec/changes/archive/` はアーカイブ済みの履歴。編集しない。
- バンドル ID（`app.kikijima.Kikijima`）を変えると録音の許可が外れる。変える前にユーザーに確認する。

## Git
- `main` に直接コミットする。コミットメッセージは日本語（要約 1 行 + 必要なら本文）。
- コミット前に `swift test` と `./scripts/check-imports.sh` を通す。
- `build/`、`.build/`、`Config/Local.xcconfig` はコミットしない（`.gitignore` 済み）。
