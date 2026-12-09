## 1. リポジトリとプロジェクトの雛形

- [x] 1.1 `git init` し、Xcode / SwiftPM 向けの `.gitignore`（`xcuserdata/`, `.build/`, `DerivedData/`, `.swiftpm/` など）を追加する。`git status` に生成物が出ないことで確認する
- [x] 1.2 `Packages/KikijimaKit/Package.swift` を作り、`Domain` / `Application` / `Presentation` / `Infrastructure` / `UI` の5ターゲットと3つのテストターゲットを design D1 の依存関係どおりに定義する（`platforms: .macOS(.v26)`、Swift 6 言語モード）。`swift build` が通ることで確認する
- [x] 1.3 `UI` ターゲットに `sindresorhus/KeyboardShortcuts` を依存として追加し、`swift build` で解決・ビルドできることを確認する
- [x] 1.4 `Domain` から `Application` を一時的に import するとビルドが失敗すること（ターゲット間の依存方向が強制されていること）を確認し、一時コードを戻す
- [x] 1.5 design D1 の import 検査スクリプト `scripts/check-imports.sh` を作る。`Domain` に一時的に `import AppKit` を書くと非ゼロ終了し、戻すとゼロ終了することで確認する
- [x] 1.6 `Kikijima.xcodeproj` を作成し（アプリターゲットのみ、SwiftUI ライフサイクル）、ローカルパッケージ `Packages/KikijimaKit` を参照させる。`xcodebuild -scheme Kikijima build` が通ることで確認する
- [x] 1.7 アプリターゲットの設定を行う: `LSUIElement = YES`、`NSAudioCaptureUsageDescription`（日本語）、App Sandbox 無効、Hardened Runtime 無効。署名は既定を ad-hoc とし、git 管理外の `Config/Local.xcconfig` で開発者自身の証明書（この Mac では既存の Apple Development 証明書）に上書きする。ビルドした `.app` の `codesign -d -r-` で、署名の要件が証明書に結び付いていることを確認する

## 2. 技術スパイク（実機での前提確認）

- [x] 2.1 Chrome で YouTube を再生中に `kAudioHardwarePropertyProcessObjectList` を列挙し、音を出しているプロセスのバンドルIDが `com.google.Chrome` または `com.google.Chrome.` で始まるものであることを確認し、結果を design D6 の注記に追記する
- [x] 2.2 SwiftUI を介さずに en→ja の `TranslationSession` を作って1文を翻訳できるかを確認する。できなければ design D8 の退避策を採用すると design に追記する

## 3. Domain（ロジックの中心・テスト駆動）

- [x] 3.1 `TranscriptEvent`、`SentenceID`、`Sentence`、`TranslationState` を定義し、`swift build` が通ることを確認する
- [x] 3.2 文の分割関数を実装する（`.` `?` `!` + 空白で区切る、終端記号のない残りも1文にする）。複数文・終端なし・空文字・空白のみのケースを Swift Testing でテストし `swift test` が通ることを確認する
- [x] 3.3 `SubtitleBoard.apply(_:)` を実装する（volatile の置き換え、finalized の分割・追加・最大2件への切り詰め・volatile のクリア、新しく確定した文の返却）。spec「直前の確定文を最大2文まで残す」の各シナリオに対応するテストが通ることを確認する
- [x] 3.4 `SubtitleBoard.attach(_:to:)` を実装する（ID で対応付け、表示から外れた文への訳は無視、失敗は `.failed`）。spec「訳が届く順番が入れ替わる」「押し出された後に訳が届く」「1文の翻訳が失敗する」に対応するテストが通ることを確認する
- [x] 3.5 `AppSettings`（原点・ロック・日本語表示・対象アプリのバンドルID）と既定値を定義し、`Codable` の往復テストが通ることを確認する
- [x] 3.6 保存位置の補正関数（画面の可視矩形の配列と字幕サイズを受け取り、収まらなければメイン画面の下端中央を返す）を実装し、「保存位置の画面がなくなった」「初回起動」のテストが通ることを確認する

## 4. Application（ユースケースと Port）

- [x] 4.1 design D2・D3 の Port（`SpeechSource`、`Translator`、`AudioAppCatalog`、`LanguageAssets`、`SettingsStore`、`CaptionOutput`）とエラー型（`permissionDenied`、`sourceAppTerminated`、`assetsUnavailable` など）、`SessionState` を定義し、`swift build` が通ることを確認する
- [x] 4.2 テスト用の偽実装（決まったイベント列を流す `SpeechSource`、遅延・失敗・順序を制御できる `Translator`、記録するだけの `CaptionOutput` など）を `ApplicationTests` に用意する
- [x] 4.3 `CaptionSession.start(app:)` を実装する（モデル確認→必要なら準備の同意待ち→ストリーム購読→board 更新→確定文ごとに翻訳 Task→render）。翻訳モデルを断ったときに英語だけで開始すること、音声認識モデルを断ったときに開始しないことをテストで確認する
- [x] 4.4 `CaptionSession.stop()` と異常終了の扱いを実装する（Task のキャンセル、`sourceAppTerminated` / `permissionDenied` で `stopped(reason)` を出す）。「対象アプリが終了する」「許可が拒否されている」に対応するテストが通ることを確認する
- [x] 4.5 `ToggleJapanese`、`ToggleLock`、`MoveOverlay`、`SelectAudioApp`、`ListAudioApps` を実装し、それぞれ設定が保存されること、日本語を非表示にしても翻訳依頼が続くことをテストで確認する

## 5. Presentation

- [x] 5.1 `CaptionOutput` を実装する Presenter と、`@Observable` の `SubtitleViewModel`（表示行の配列: 英文/訳/翻訳中/強調の有無）を実装する。日本語オフで訳の行が出ないこと、強調が最新の確定文と認識途中の文に付くことをテストで確認する
- [x] 5.2 メニュー用の `MenuViewModel`（開始/停止の可否と文言、日本語・ロックの状態、停止理由の文言、対象アプリ一覧）を実装し、「対象アプリ未選択では開始できない」「停止理由を確認する」に対応するテストが通ることを確認する

## 6. Infrastructure

- [x] 6.1 `CoreAudioAudioAppCatalog` を実装する（プロセス列挙、補助プロセスの本体アプリへの束ね、アプリ名とアイコンの解決）。Chrome 再生中に一覧へ Chrome が1件だけ出ることを手動で確認する
- [x] 6.2 `ProcessTapCapture` を実装する（対象プロセス群の Tap、プライベート集約デバイス、IOProc から `AsyncStream` への受け渡し、プロセス消滅の監視、後始末）。Chrome の音声のバッファが届き、再生音がそのまま聞こえることを手動で確認する
- [x] 6.3 `AnalyzerTranscriber` と、6.2 と組み合わせた `SpeechSource` 実装を作る（フォーマット変換、volatile/final の振り分け）。Chrome の英語動画で `TranscriptEvent` が流れることをログで確認する
- [x] 6.4 `AppleLanguageAssets` を実装する（`AssetInventory` と `LanguageAvailability` で状態取得・準備）。モデル未導入の環境（または削除後）でダウンロードが始まることを手動で確認する
- [x] 6.5 `AppleTranslator` を実装する（2.2 の結果に従う）。1文が日本語に訳されることを手動で確認する
- [x] 6.6 `UserDefaultsSettingsStore` を実装し、一時的な suite を使った保存・読込の往復テストが通ることを確認する

## 7. UI

- [x] 7.1 `SubtitleView`（SwiftUI）を実装する。二段表示、翻訳中の印、強調、日本語オフ時に行が詰まること、編集モードの枠と見本の文を、Xcode Preview またはアプリ上で目視確認する
- [x] 7.2 `OverlayPanel`（`NSPanel`）を design D9 の設定で実装する。Orca 前面時に字幕が上に出てフォーカスを奪わないこと、Space 切替・フルスクリーン上でも見えること、ロック中にクリックが下に通ること、編集モードでドラッグでき離した位置が保存されることを手動で確認する
- [x] 7.3 `MenuBarExtra` のメニューを実装する（開始/停止、対象アプリ選択、日本語、ロック、設定、終了、状態と停止理由の表示、実行中のアイコン）。各項目が動作することを手動で確認する
- [x] 7.4 `KeyboardShortcuts` で `toggleJapanese`（⌥⌘J）と `toggleLock`（⌥⌘L）を定義・登録し、設定画面に `Recorder` を置く。他アプリ前面かつロック中でも効くこと、変更・解除が即座に反映され再起動後も保たれることを手動で確認する
- [x] 7.5 初回のモデル準備の同意ダイアログと、録音許可がないときの案内（システム設定を開くボタン付き）を実装し、それぞれの状況で表示されることを手動で確認する

## 8. 組み立てと結合確認

- [x] 8.1 `AppContainer` で全依存を組み立て、`KikijimaApp` から起動する。起動時に保存された設定（位置・ロック・日本語・対象アプリ）が復元されることを手動で確認する
- [x] 8.2 Orca を前面にし Chrome で英語のポッドキャストを10分間流す結合確認を行う: 英語が遅れなく出る、訳が後から付く、直前2文が残る、⌥⌘J と ⌥⌘L が効く、Chrome 終了で停止理由が出る。気づいた問題を記録し、spec の範囲内のものは修正する
- [x] 8.3 `swift test` と `scripts/check-imports.sh` が通り、`xcodebuild -scheme Kikijima build` が警告（strict concurrency を含む）なしで通ることを確認する
