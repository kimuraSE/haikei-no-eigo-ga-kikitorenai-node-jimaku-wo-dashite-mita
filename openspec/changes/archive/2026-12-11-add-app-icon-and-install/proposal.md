## Why

今は起動のたびに `open build/DerivedData/Build/Products/Debug/Kikijima.app` のように長いパスを打つ必要があり、日常的に使うアプリとして手間がかかる。アプリにはアイコンもなく（macOS の汎用アイコン）、決まった場所にも入っていないので、Launchpad や Finder から見つけてクリックで起動することができない。

## What Changes

- アプリに固有のアイコン（耳と字幕の線を組み合わせた絵）を付ける。元画像は画像生成で作ったものを使い、リポジトリに残して作り直せるようにする。
- 1 つのコマンドでアプリをビルドして `/Applications` に入れられるようにする。以後は Launchpad・Finder・Spotlight（好みで Dock）のアイコンをクリックするだけで起動できる。
- 入れ直すときは、起動中のアプリを終了してから置き換える。署名が ad-hoc のときは、録音の許可が外れることを警告する。
- メニューバーのアイコン（SF Symbol）と、起動後の振る舞いは変えない。ログイン時の自動起動と Homebrew での配布は扱わない。

## Capabilities

### New Capabilities

- `app-installation`: アプリ固有のアイコンを持ち、`/Applications` に入れてアイコンのクリックで起動できること。入れ直しても録音の許可を保つこと。

### Modified Capabilities

（なし）

## Impact

- 追加: アイコンの元画像、アイコンを書き出すスクリプト、アセットカタログ（`App/Assets.xcassets`）、インストールスクリプト（`scripts/install.sh`）。
- 変更: Xcode プロジェクトのビルド設定（アプリのアイコン名）、AGENTS.md の「ビルド・実行」。
- KikijimaKit のコード、仕様済みの振る舞い、保存データ、依存ライブラリは変わらない。
