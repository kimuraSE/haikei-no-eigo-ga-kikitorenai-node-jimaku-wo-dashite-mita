## Context

- 署名の既定は ad-hoc（`Config/Kikijima.xcconfig`）で、git 管理外の `Config/Local.xcconfig` で開発用の証明書に上書きしている。開発用の証明書（Apple Development）の署名には、本名・証明書の ID・チーム ID が入る。
- `scripts/install.sh` は、手元の Release ビルドを `/Applications` に入れる開発者向けの手段で、署名は xcconfig の設定に従う。
- 依存は KeyboardShortcuts 2.4.0（MIT）だけ。ライセンス文は SwiftPM の取得物（`build/DerivedData/SourcePackages/checkouts/KeyboardShortcuts/license`）にある。
- アプリは Apple シリコンと Intel の両方を含む（Release のビルドで確認済み）。
- コミットの作者は `kimuraSE` に統一済み。GitHub のリポジトリは非公開で作り直し済み。
- Homebrew は 2026-09-01 から、公証のないアプリを本家の cask で扱わず、Gatekeeper を回避する `--no-quarantine` も廃止した。今回は Homebrew を使わない（proposal.md を参照）。

## Goals / Non-Goals

**Goals:**
- 1 つのコマンドで、配布用の署名をした配布物（zip）を作り、GitHub Releases に下書きとして載せる。
- 配布物から個人を特定できる情報が漏れないことを、スクリプトで機械的に確かめる。
- 公開に必要な文書（LICENSE、第三者の表記、README）をそろえる。

**Non-Goals:**
- 公証、Developer ID、Homebrew tap、DMG、アプリ内の自動更新、アプリ内の「このアプリについて」画面。
- 開発用ビルド（Debug と `scripts/install.sh`）の署名の変更。

## Decisions

### D1. 配布用の署名は「ad-hoc でビルドしてから署名し直す」
`scripts/release.sh` は、Release を `CODE_SIGN_IDENTITY=-`（ad-hoc）でビルドする。そのあと `codesign --force --sign "<配布用証明書の名前>" --entitlements App/Kikijima.entitlements` でアプリに署名し直す。

- ビルド時に配布用の証明書を指定する方法も考えたが、採らない。自作の証明書は Xcode の署名の検証に通らないことがあり、`Local.xcconfig` の開発用の設定が紛れ込む余地もある。署名し直す方法なら、配布物の署名者を確実に 1 つに決められる。
- 配布用の証明書は、環境変数 `KIKIJIMA_RELEASE_IDENTITY` に名前か SHA-1 で渡す（既定は `Kikijima Release`）。スクリプトはキーチェーンから SHA-1 を引いて署名に使う。同じ名前の証明書が複数あれば、取り違えないよう止める。リポジトリには証明書の ID も中身も書かない。
- 配布物の出力先は `build/release/`（git 管理外）にする。開発用の `build/DerivedData` と分ける。

### D2. 個人情報の混入をスクリプトで止める
署名し直した後、次のどれかに当たれば、配布物を作らずにエラーで止める。

1. `codesign -dvv` の `Authority` が、配布用の証明書の名前と完全に一致しない（`Apple Development`・`Developer ID`・`Apple Distribution` の混入を含む）。
2. 署名から取り出した証明書（`codesign -d --extract-certificates`）の Subject に、共通名（CN）と国（C）以外の項目がある（メールアドレス・組織名など）。国は、証明書アシスタントでは空にできず、個人を特定する情報でもないので許す。
3. `TeamIdentifier` が `not set` 以外である。
4. `codesign --verify --strict` に通らない。
5. 配布物の中のファイル（`strings`）に、ホームのパス（`/Users/`）かリリースする人のユーザー名が含まれる。ビルドしたパスなどが埋め込まれた場合に備える（今のビルドでは、ソースのパスはモジュールからの相対パスだけ）。

これは仕様の「別の証明書で署名してしまった」場面を満たす仕組みで、確認には意図的に開発用の証明書の名前を渡して止まることを使う。

### D3. 配布物の形
`Kikijima-<版>.zip` を `ditto -c -k --sequesterRsrc --keepParent` で作る。中身は `Kikijima-<版>/` フォルダで、その下に `Kikijima.app`、`LICENSE`、`THIRD_PARTY_NOTICES.md` を入れる。版は Xcode の `MARKETING_VERSION`（今は 0.1.0）から読む。zip の SHA-256 を表示し、Release の説明にも載せる。

### D4. Release は下書きで作る
`gh release create v<版> <zip> --draft --title "Kikijima <版>" --notes-file <生成したメモ>` で下書きを作り、公開はリリースする人が GitHub で中身を確かめてから行う。外部に出る操作を、確認なしに完了させないためである。

スクリプトは、次の条件を事前に確かめて満たさなければ止まる。

- 作業ツリーに未コミットの変更がない。
- `main` にいて、`origin/main` と一致している。
- タグ `v<版>` がまだない。

`--no-upload` を付けると、zip を作るところまでで止まる（試しに作るとき用）。

### D5. 配布専用の証明書の作り方（リリースする人の手作業）
キーチェーンアクセスの「証明書アシスタント」で、「自己署名ルート」、種類「コード署名」の証明書を作る。名前は `Kikijima Release` とする。「デフォルトを無効化」を選び、有効期間を 7300 日（20 年）にして、名前以外の欄（メールアドレス・組織・部署・所在地）を空にする（国だけは空にできない）。既定の有効期間は 1 年で、期限が来て証明書を替えると利用者の録音の許可が外れるため、長くしておく。証明書と秘密鍵は書き出してパスワード付きで控えを取り、リポジトリの外に保管する。失うと、利用者は更新時に録音の許可を求め直されるからである。

### D6. ライセンスと表記
- `LICENSE` は MIT の標準文で、`Copyright (c) 2026 kimuraSE` とする。
- `THIRD_PARTY_NOTICES.md` には、KeyboardShortcuts の名前・版・URL・ライセンス全文を、取得物の `license` からそのまま写す。
- アイコンは生成 AI（Google の画像生成）で作ったことを README に書く。元画像には、生成 AI 製であることを示す来歴情報（C2PA）が埋め込まれている。

### D7. README の構成（日本語）
1. 概要（字幕の見た目を文章で説明する）
2. できること
3. 必要な環境（macOS 26 以上、Apple シリコン／Intel）
4. 入れ方（Releases から。初回の「このまま開く」の手順）
5. 使い方
6. 必要な許可（画面とシステムオーディオの録音、言語モデルのダウンロード）
7. プライバシー（音声と字幕は端末の外に送らず、保存もしない）
8. 制限（英語の音声だけ、など）
9. ソースからのビルド（`scripts/install.sh`）
10. ライセンスと謝辞（KeyboardShortcuts、アイコンが生成 AI 製であること）

画面のスクリーンショットは載せず、使い方はすべて文章で伝える（ユーザーの判断）。画面の撮影に他人の動画や個人情報が写り込む心配もなくなる。タイトルの下には、アプリのアイコン（リポジトリ内の `icon_128x128@2x.png`）と、技術のバッジ（shields.io の静的なバッジ：Swift 6、macOS 26 以上、SwiftUI + AppKit、端末内で処理、MIT）を中央揃えで置く。リポジトリが非公開の間も表示が崩れないよう、GitHub の情報を読む動的なバッジは使わない。

## Risks / Trade-offs

- [自作の証明書で `codesign` が使えない（信頼されていない、など）] → 証明書アシスタントで「コード署名」の種類を選べば、通常は `codesign` で使える。使えない場合は、キーチェーンで「コード署名」を常に信頼する設定に変える。それでも駄目なら、配布だけ ad-hoc 署名にする（その場合、利用者は更新のたびに録音を許可し直すことになるので、README に書く）。
- [README の「このまま開く」の文言や画面が macOS の版で変わる] → 実機（macOS 26）で撮った画面と文言を使い、版を明記する。
- [初回の Gatekeeper の手間で使ってもらえない] → 受け入れる。使ってくれる人が増えたら公証を検討する（Non-Goals）。
- [Release を公開した後に問題が見つかる] → 下書きで確かめてから公開する（D4）。公開後は、新しい版を出して直す。
- [第三者の表記の写し間違い] → 取得物の `license` と機械的に比べて一致を確かめる。

## Migration Plan

公開は次の順で行う（tasks.md の 4 に対応）。

1. 最終点検
2. 控えの ref の削除
3. 説明文とトピックの設定
4. リポジトリを公開に切り替える
5. 下書きの Release を公開する

戻すときは、リポジトリを非公開に戻し、Release を削除する。
