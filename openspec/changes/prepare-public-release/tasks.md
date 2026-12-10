## 1. ライセンスと表記

- [x] 1.1 `LICENSE` を MIT の標準文で置く（`Copyright (c) 2026 kimuraSE`）。本名やメールアドレスが入っていないことを `grep` で確かめる
- [x] 1.2 `THIRD_PARTY_NOTICES.md` に KeyboardShortcuts（2.4.0、URL）のライセンス全文を載せる。取得物の `build/DerivedData/SourcePackages/checkouts/KeyboardShortcuts/license` と本文が一致することを `diff` で確かめる

## 2. 配布用の証明書と配布物

- [x] 2.1 （リリースする人の作業）キーチェーンアクセスの証明書アシスタントで、自己署名ルート・種類「コード署名」・名前 `Kikijima Release` の証明書を作る（メールアドレス・組織名は入れない）。証明書と秘密鍵をパスワード付きで書き出し、リポジトリの外に控える。`security find-identity -p codesigning` に `Kikijima Release` が出ることを確かめる
- [x] 2.2 `scripts/release.sh` を作る。前提の確認 → ad-hoc で Release ビルド → 配布用の証明書で署名し直す → 個人情報の検査（design D2）→ `Kikijima-<版>/` に app・LICENSE・THIRD_PARTY_NOTICES.md を入れて zip → SHA-256 を表示 → Release を下書きで作る、の順に処理する。`--no-upload` では zip までで止める。`./scripts/release.sh --no-upload` で `build/release/Kikijima-0.1.0.zip` ができることを確かめる
- [x] 2.3 2.2 の zip を作業用の場所で展開し、次の 4 点を確かめる
  - 中身が app・LICENSE・THIRD_PARTY_NOTICES.md であること
  - `codesign -dvv` の署名者が `Kikijima Release` だけで、`TeamIdentifier=not set` であること
  - 取り出した証明書の Subject が CN だけ（または CN と国だけ）であること
  - `codesign --verify --strict` に通ること
- [x] 2.4 `KIKIJIMA_RELEASE_IDENTITY` に開発用の証明書の名前を渡して `./scripts/release.sh --no-upload` を実行し、「署名が配布用でない」として zip が作られずに止まることを確かめる

## 3. README とドキュメント

- [x] 3.1 README に画像を載せるかを決める（ユーザーの判断で、スクリーンショットは使わずに文章で伝える。タイトルの下にアプリのアイコンと技術のバッジだけを置く）
- [x] 3.2 `README.md`（日本語）を design D7 の構成で書く。書いたコマンドと手順が `scripts/install.sh`・`scripts/release.sh` と一致すること、参照する画像がアイコンとバッジだけで、アイコンのパスが存在すること、本名・メールアドレスが入っていないことを確かめる
- [x] 3.3 AGENTS.md にリリースの手順（`scripts/release.sh`、配布用の証明書、下書きの Release）と、「配布物は配布用の証明書以外で署名しない」決まりを加える。`swift test` と `./scripts/check-imports.sh` が通ることを確かめる

## 4. 最終点検と公開

- [ ] 4.1 公開前の最終点検をする。main の全履歴と全ファイル、配布物の zip に、秘密情報と個人情報（本名、メールアドレス、チーム ID、証明書の ID、ホームのパス）がないことを `git grep` と `strings` で確かめる。結果をユーザーに報告する
- [x] 4.2 （リリースする人の作業）まだ Kikijima を入れたことのない別のユーザーアカウントで、README の手順どおり zip から入れる。次の 3 点を確かめる
  - 「このまま開く」で起動できること
  - 録音を許可して字幕が出ること
  - 同じ zip でもう一度入れ直しても、録音の許可を求められないこと
- [ ] 4.3 ユーザーに確認してから公開する。手順は、控えの ref（`refs/backup/main-before-email-rewrite`）の削除 → GitHub の説明文とトピックの設定 → リポジトリを公開に切り替え → `./scripts/release.sh` で `v0.1.0` の下書きの Release を作る → ユーザーが内容を確かめて公開する。最後に、公開ページで README・LICENSE・Release の zip が見えることを確かめる
