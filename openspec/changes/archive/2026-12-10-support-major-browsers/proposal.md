## Why

Safari で再生している音声が、対象アプリの一覧に出ず字幕にできない。Safari は本体とは別名の共有プロセス（`com.apple.WebKit.GPU`）から音を出しており、今の「バンドル ID の前方一致」では本体アプリに結びつけられないためである。よく使われるブラウザで字幕を使えるよう、音を出すプロセスと本体アプリの結びつけ方を改める。

## What Changes

- 音を出しているプロセスが、どのアプリのものかを特定する方法を広げる。バンドル ID の前方一致で決まらないときは、そのプロセスを起動したアプリ（責任プロセス、親プロセス）をたどって本体アプリを特定する。
- この特定方法を、対象アプリの一覧づくりと、字幕実行中に音声を取得するプロセスの選定の両方で同じものにする。
- Safari で再生中の音声が一覧に出て、字幕にできるようになる。
- 一覧に出す条件（音を出していて、Dock に出る通常のアプリであること）は変えない。ブラウザに限定する判定は入れない。結びつけが正確になる結果、Mail 内の動画や Finder のクイックルックなど、これまで一覧に出なかったアプリも音を出していれば出るようになる。
- 仕様として動作を約束するのは、実機で確かめた Google Chrome・Brave・Safari とする。Firefox・Microsoft Edge は同じ仕組みで動く見込みだが、未確認のため仕様には書かない。

## Capabilities

### New Capabilities

（なし）

### Modified Capabilities

- `app-audio-transcription`: 「音声を再生中のアプリを対象として選べる」と「対象アプリの音声だけを取得する」に、本体とは別名のプロセスから音を出すアプリ（例: Safari）の場面を加える。

## Impact

- コード: `Packages/KikijimaKit/Sources/Infrastructure/Audio/`（`AudioProcessList`、`CoreAudioAudioAppCatalog`）と、それを使う `Speech/TapSpeechSource.swift`。内側の層（Domain / Application / Presentation）と Port の形は変わらない。
- 非公開 API: 責任プロセスの取得に、システムの非公開関数を動的に呼ぶ（録音許可の確認と同じ扱い）。見つからない環境では、その段を飛ばす。
- テスト: プロセスの結びつけ規則のテストを、前方一致だけのものから3段階の規則のものへ広げる。
- 依存ライブラリの追加はない。
