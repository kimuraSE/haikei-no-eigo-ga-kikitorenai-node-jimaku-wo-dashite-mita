## Context

新規プロジェクトで、既存のコードはない（`openspec/` のみ）。動機は proposal.md の Why を参照。

設計を形づくる制約は次のとおり。

- macOS 26 以上のみ対応。これにより SpeechAnalyzer / SpeechTranscriber、Translation framework、Core Audio Process Tap をすべて前提にできる。
- 主要な Apple API（SpeechAnalyzer、Translation）は Swift 専用なので、全体を Swift 6（strict concurrency）で書く。
- クリーンアーキテクチャに準拠する。層の依存方向をレビューではなくコンパイラで守らせたい。
- 配布は自前の Homebrew tap、公証なし（別change）。App Store には出さないので App Sandbox は前提にしない。

## Goals / Non-Goals

**Goals:**

- 字幕の並べ方・翻訳の対応付けといったこのアプリ固有のルールを、Apple フレームワークなしで `swift test` だけで検証できるようにする。
- 音声の取得・認識・翻訳・表示の各部品を、内側の層に影響を与えずに差し替えられるようにする。
- 実時間で動くオーディオスレッドに重い処理を持ち込まない。

**Non-Goals:**

- 部品ごとの差し替えを実際に複数実装すること（WhisperKit や外部翻訳APIなど）。Port を用意するだけに留める。
- Infrastructure と UI の自動テスト。実機での手動確認で担保する。
- 認識言語・翻訳先の切替や見た目のカスタマイズ（proposal の「やらないこと」を参照）。

## Decisions

### D1. 層ごとに SwiftPM ターゲットを分け、依存方向をコンパイラに守らせる

```
App ──> UI ──> Presentation ──> Application ──> Domain
 │                                   ^
 └──> Infrastructure ────────────────┘
```

| ターゲット | 中身 | import してよいもの |
|---|---|---|
| `Domain` | エンティティと純粋なルール（`SubtitleBoard` など） | Foundation |
| `Application` | ユースケースと Port（protocol） | Domain |
| `Presentation` | Presenter と `@Observable` の ViewModel | Application, Domain, Observation |
| `Infrastructure` | Port の実装（Core Audio / Speech / Translation / UserDefaults） | Application, Domain, Apple 各フレームワーク |
| `UI` | SwiftUI ビュー、`NSPanel`、メニューバー、設定画面 | Presentation, AppKit, SwiftUI, KeyboardShortcuts |
| アプリターゲット | Composition Root（依存の組み立てのみ） | すべて |

- **代替案: 1ターゲットの中でフォルダだけ分ける。** 層どうしの逆向き依存（Domain → Application など）を防げないため不採用。
- **ターゲット分割で強制できる範囲の限界:** SwiftPM が止めるのはパッケージ内ターゲット間の依存だけで、システムフレームワーク（AppKit、AVFoundation など）の import はどのターゲットからでも通ってしまう。そこで、`Domain` / `Application` / `Presentation` のソースに許可リスト外の import（`Domain` と `Application` は Foundation のみ、`Presentation` はそれに加えて Observation と内側の層）がないかを調べる検査スクリプト `scripts/check-imports.sh` を用意し、テストと同じタイミングで実行する。
- さらに、SwiftPM は既定ではパッケージ内ターゲットの宣言外 import も（ビルド済みモジュールが見えていれば）通してしまうことが実装時に分かった。`swift build --explicit-target-dependency-import-check error` で検出できるので、同スクリプトの中でこのビルドも実行する。
- ショートカットの登録（KeyboardShortcuts）は入力側のドライバなので UI ターゲットに置き、押されたら Presentation のコマンド（＝ユースケース呼び出し）を叩く。

### D2. 音声データは Infrastructure の外に出さない（`SpeechSource` Port）

音声の取得と認識を Infrastructure 内で組み合わせ、内側の層には「文字の出来事」だけを流す。

```
+------------------------- Infrastructure --------------------------+
| ProcessTapCapture --AVAudioPCMBuffer--> AnalyzerTranscriber        |
|        (Core Audio)                        (SpeechAnalyzer)        |
+-------------------------------------------------|-----------------+
                                                  | TranscriptEvent
                                                  v
                       Application: SpeechSource（Port）
```

```swift
// Application/Ports（イメージ）
protocol SpeechSource: Sendable {
    func transcripts(of app: AudioApp) -> AsyncThrowingStream<TranscriptEvent, Error>
}
enum TranscriptEvent: Sendable, Equatable {
    case volatile(String)    // 認識途中。直前の volatile を置き換える
    case finalized(String)   // 確定。以後変わらない
}
```

- **代替案: 音声バッファもユースケースを経由させる。** Domain/Application が `AVAudioPCMBuffer` を知るか、独自型へ詰め替えてコピーすることになる。得るもの（取得部と認識部を内側から個別に差し替えられる）に対してコストが大きいので不採用。取得元を変えたいときは Infrastructure の中で組み合わせを変える。
- テストでは、決まった `TranscriptEvent` の列を流す偽の `SpeechSource` を使う。

### D3. その他の Port

```swift
protocol Translator: Sendable {
    func translate(_ english: String) async throws -> String
}
protocol AudioAppCatalog: Sendable {
    func appsPlayingAudio() async -> [AudioApp]   // 本体アプリ単位に束ねて返す
}
protocol LanguageAssets: Sendable {               // 認識・翻訳モデルの有無と準備
    func status() async -> AssetStatus            // speech / translation それぞれ installed|needsDownload|unsupported
    func prepare(_ kind: AssetKind) async throws
}
protocol SettingsStore: Sendable {
    func load() -> AppSettings
    func save(_ settings: AppSettings)
}
@MainActor protocol CaptionOutput: AnyObject {   // Presenter が実装する出力 Port
    func render(_ board: SubtitleBoard)
    func render(_ state: SessionState)            // idle / preparing / running / stopped(reason)
}
```

権限（オーディオ録音）は事前に問い合わせる公開APIがないため Port を設けず、`SpeechSource` が開始時に投げるエラー（`.permissionDenied`）として扱う。
実装では、許可がないと Tap は無音を返すだけでエラーにならないため、Apple のサンプル（AudioCap）と同じく TCC の非公開関数（`TCCAccessPreflight` / `TCCAccessRequest`、サービス `kTCCServiceAudioCapture`）を `dlopen` で呼んで確認・要求する。関数が見つからない環境では確認を省き、取得をそのまま試みる（この場合、拒否されていても無音の字幕になるだけで検知できない）。

### D4. Domain の中心は `SubtitleBoard`

画面に出す状態をすべて値型で持ち、ルールをここに集める。

```swift
struct Sentence: Identifiable, Sendable, Equatable {
    let id: SentenceID          // 単調増加の連番
    let english: String
    var translation: TranslationState   // .pending / .done(String) / .failed
}
struct SubtitleBoard: Sendable, Equatable {
    private(set) var history: [Sentence]   // 確定文。新しいものが末尾。最大 2 件
    private(set) var volatileText: String  // 認識途中の行
    var showsJapanese: Bool
    static let historyLimit = 2

    /// 確定で新たに生まれた文を返す（翻訳の依頼に使う）
    mutating func apply(_ event: TranscriptEvent) -> [Sentence]
    /// 対象が history に残っていなければ何もしない（＝押し出された文の訳は捨てる）
    mutating func attach(_ result: TranslationState, to id: SentenceID)
}
```

ルール:

- `.volatile(t)` は `volatileText = t`。
- `.finalized(t)` は `t` を文に分割して `history` の末尾に追加し、`historyLimit` を超えた古い文を捨て、`volatileText` を空にする。
- 文の分割: `.` `?` `!` の直後に空白が来る位置で区切る。区切り文字で終わらない残りも1文として確定させる（次の確定を待たない＝遅延を増やさない）。`Mr.` などの略語での誤分割は許容する（表示が1行増えるだけで害が小さい）。
- 日本語の表示切替は `AppSettings.showsJapanese` を変えるだけで、翻訳の依頼は止めない（spec: 非表示中も翻訳を続ける）。実装時に、`SubtitleBoard` には表示設定を持たせず「何を表示しうるか」だけを持たせる形に改めた（表示するかどうかは Presenter が設定と組み合わせて決める）。上のコード例の `showsJapanese` はこの理由で `SubtitleBoard` から外し、代わりに翻訳の有無を表す `translatesSentences` を持つ。
- 画面座標は Domain 独自の `ScreenPoint` / `ScreenSize` / `ScreenRect` で表す。Foundation だけでは `CGRect` の演算（`width`、`intersection` など）が使えず、CoreGraphics を import すると D1 の規則に反するため。

### D5. 並行処理: ユースケースと `SubtitleBoard` は `@MainActor`

- 字幕の更新は毎秒数回程度で、最終的に UI に届く。`@MainActor` のクラス `CaptionSession`（ユースケースの実体）が `SubtitleBoard` を持ち、すべての変更をメインアクタで直列に行う。actor を分けると UI への受け渡しで余計な `await` が増えるだけなので採らない。
- 翻訳は文ごとに子 `Task` を作って並行に投げ、結果は `@MainActor` に戻って `attach` する。順序の入れ替わりは `SentenceID` で吸収する。
- 停止時はセッションの `Task` をキャンセルし、`AsyncThrowingStream` の `onTermination` で Tap と Analyzer を後始末する。

### D6. 音声の取得: Core Audio Process Tap と補助プロセスの束ね

- `kAudioHardwarePropertyProcessObjectList` で音声プロセスを列挙し、各プロセスの `kAudioProcessPropertyBundleID` を読む。
- **Chrome などは本体ではなく補助プロセスが音を鳴らす**（例: `com.google.Chrome.helper`）。そこで、バンドルIDが選択アプリのバンドルIDと一致または `<bundleID>.` で始まるプロセスをまとめて対象にする。`AudioAppCatalog` も同じ規則で補助プロセスを本体アプリに束ねて一覧に出す。
- `CATapDescription(stereoMixdownOfProcesses:)` で Tap を作り（ミュートしない）、Tap を含むプライベートな集約デバイスを作って IOProc で受け取る。
- IOProc は実時間スレッドで動くので、そこではバッファを `AsyncStream` の continuation に渡すだけにする（ロック・メモリ確保・ログ出力をしない）。
- 対象プロセスの消滅は、プロセスオブジェクトのプロパティ監視で検知し、ストリームをエラー（`.sourceAppTerminated`）で終える。
- **スパイク結果（タスク2.1）:** Brave（Chromium系）で再生中、音声プロセスは本体 `com.brave.Browser` ではなく補助プロセス `com.brave.Browser.helper` が `IsRunningOutput=1` だった。本体の音声プロセスオブジェクトも存在するが出力していない。Chrome も同じ Chromium の構成（`com.google.Chrome.helper`）であり、前方一致の規則で束ねられる。補助プロセスは `NSRunningApplication` から名前が取れないため、表示名は本体アプリから解決する。Chrome 自体での確認は結合確認（8.2）で行う。
- **代替案: ScreenCaptureKit。** 画面収録の許可が必要になり、ユーザーへの説明が重くなるので不採用。

### D7. 音声認識: SpeechAnalyzer + SpeechTranscriber

- `SpeechTranscriber(locale: en-US)` を volatile 結果ありの設定で作り、`SpeechAnalyzer` に載せる。結果の `isFinal` で `.volatile` / `.finalized` に振り分ける。
- Tap の音声フォーマットを `SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith:)` の形式に `AVAudioConverter` で変換してから入力する。変換は IOProc の外（ストリームを読む側）で行う。
- モデルの有無と準備は `AssetInventory` で行い、`LanguageAssets` の実装に含める。

### D8. 翻訳: Translation framework を SwiftUI に依存せず使う

- macOS 26 で追加された、SwiftUI の `.translationTask` を介さずに導入済みの言語で `TranslationSession` を作る方法を使う。`LanguageAvailability` で en→ja の状態を確認する。
- 翻訳モデルのダウンロードはシステムの確認UIを伴うため、`LanguageAssets.prepare(.translation)` から起動する。
- **スパイク結果（タスク2.2）:** en→ja が導入済みの環境で、`TranslationSession(installedSource:target:)` による翻訳は SwiftUI なしで成功した。ただしこのセッションは `canRequestDownloads == false` で、言語モデルのダウンロードは要求できない。そこで **翻訳（`Translator`）は SwiftUI 非依存のセッションで行い、翻訳モデルのダウンロード（`LanguageAssets.prepare(.translation)`）だけは小さなウィンドウに SwiftUI の `.translationTask` を載せて `prepareTranslation()` を呼ぶ**（システムのダウンロード確認が表示される）。この実装は Infrastructure に置く。
- 音声認識側は、モデル未導入の状態では `SpeechAnalyzer.bestAvailableAudioFormat` が `nil` を返した。フォーマットの取得はモデルの準備後に行う。
- 上記APIが期待どおりに使えない場合の退避策: UI ターゲットに不可視の SwiftUI ビューを置き、`.translationTask` で得たセッションを `Translator` 実装に渡す。どちらでも Port（`Translator`）の形は変わらない。

### D9. 字幕オーバーレイ: 非アクティブ化パネル

- `NSPanel`（`.nonactivatingPanel`, `.borderless`）、`level = .floating`、`collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]`、`hidesOnDeactivate = false`、`becomesKey` は不可。中身は `NSHostingView` に載せた SwiftUI の字幕ビュー。
- ロックは `ignoresMouseEvents = true` に対応させる。編集モードでは `isMovableByWindowBackground = true` で背景ドラッグにより移動させ、枠線と「ドラッグで移動」の表示を出す。
- 移動の完了（`windowDidMove` を短く間引いたもの）で `MoveOverlay` ユースケースを呼び、原点を保存する。保存はユースケース経由で行い、UI は保存方法を知らない。
- 起動時に、保存された原点が `NSScreen.screens` のいずれかの可視領域に収まるかを判定し、収まらなければメイン画面の下端中央に置く。この判定は画面の矩形を引数に取る純粋関数として Domain に置き、テストする。

### D10. 操作: MenuBarExtra + KeyboardShortcuts

- アプリターゲットの `Info.plist` で `LSUIElement = YES`（Dock に出さない）。メニューは SwiftUI の `MenuBarExtra`、設定画面は `Settings` シーン。
- グローバルショートカットは `KeyboardShortcuts` を使い、`toggleJapanese`（既定 ⌥⌘J）と `toggleLock`（既定 ⌥⌘L）を定義する。設定画面には同ライブラリの `Recorder` を置く。値の保存はライブラリに任せる（`SettingsStore` の対象外）。
- **代替案: Carbon の `RegisterEventHotKey` を直接使う。** 依存は減るが、ショートカットの記録UI・衝突検出・保存を自作することになるので不採用。

### D11. 設定の保存

`AppSettings`（Domain の値型: 原点、ロック、日本語表示、対象アプリのバンドルID）を `UserDefaults` に1つのキーで JSON として保存する。音声・字幕本文は保存しない。

### D12. プロジェクトの形

```
Kikijima.xcodeproj               # アプリターゲットのみ。ローカルパッケージを参照
App/                             # KikijimaApp.swift, AppContainer.swift, Info.plist, Kikijima.entitlements
Packages/KikijimaKit/
  Package.swift                  # platforms: .macOS(.v26), swift-tools 6.x
  Sources/{Domain,Application,Presentation,Infrastructure,UI}/
  Tests/{DomainTests,ApplicationTests,PresentationTests}/   # Swift Testing
```

- アプリターゲットは App Sandbox を無効、Hardened Runtime は無効（公証しないため。配布changeで見直す）。`Info.plist` に `NSAudioCaptureUsageDescription` を日本語で記載する。
- **代替案: XcodeGen / Tuist で生成、または SwiftPM だけでスクリプトから `.app` を組む。** 依存ツールが増えるか、署名・Info.plist の扱いが手作業になるので不採用。`.xcodeproj` はロジックを持たないので差分は小さく保てる。

## Risks / Trade-offs

- [Chrome の補助プロセスのバンドルIDや、音を鳴らすプロセスの構成が将来変わる] → 前方一致で束ねる規則を `AudioAppCatalog` 実装1か所に閉じ込める。最初のタスクで実機検証（スパイク）を行う。
- [SpeechTranscriber の確定の粒度が文と一致しない（長すぎる/短すぎる）] → D4 の分割規則で吸収する。それでも長すぎる場合の上限文字数による強制分割は、実際の挙動を見てから Domain に追加する（spec は変わらない）。
- [SwiftUI 非依存の `TranslationSession` 生成が想定どおり動かない] → D8 の退避策（不可視ビュー＋`.translationTask`）に切り替える。Port は変わらない。
- [アドホック署名だとビルドのたびにオーディオ録音の許可が外れ、開発中に何度も許可し直すことになる] → 署名設定を `Config/Kikijima.xcconfig` に置き、既定は ad-hoc（誰でもビルドできる）、git 管理外の `Config/Local.xcconfig` で開発者自身の証明書に上書きする。実装時に、開発者の Mac に有効な Apple Development 証明書があったため、開発ビルドはそれで署名すると決めた（自作証明書を作る手間が要らない）。配布用の署名は配布 change で決める。
- [`.floating` レベルでは一部のフルスクリーン動画やシステムUIの下に隠れる可能性] → まずは `.floating` + `.fullScreenAuxiliary` で実機確認し、不足なら `.statusBar` レベルへ上げる。
- [手書きの `project.pbxproj` は壊れやすい] → Xcode で一度作成してコミットし、以後はファイル追加をパッケージ側で行う（パッケージ側のファイル追加では `.xcodeproj` は変わらない）。

## Migration Plan

新規アプリのため移行はない。ロールバックはアプリの削除のみで、残るのは UserDefaults の設定とオーディオ録音の許可（システム設定から取り消せる）。

## Open Questions

- 最新の確定文と認識途中の文を「目立たせる」具体的な表現（不透明度、文字の太さ）。実機で見ながら決める。spec の「より目立つ」を満たせばよい。
- 字幕の幅（固定幅か、内容に合わせるか）。初期は画面幅の 60% 固定で始め、使いながら調整する。
