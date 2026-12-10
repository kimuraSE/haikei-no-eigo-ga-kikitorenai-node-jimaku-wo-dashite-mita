## Context

動機は proposal.md の Why を参照。

現状（アーカイブ済み `2026-12-09-add-live-subtitle-overlay` の design D6）では、音声プロセスの `kAudioProcessPropertyBundleID` が本体アプリのバンドル ID と一致するか `<本体ID>.` で始まるときに、そのプロセスを本体アプリに束ねている。この規則は `AudioProcessList.process(_:belongsTo:)` にあり、`CoreAudioAudioAppCatalog`（一覧づくり）と `AudioProcessList.objectIDs(of:)`（字幕開始時に Tap に渡すプロセスの選定）の両方が使っている。

この Mac で Core Audio のプロセス一覧を調べた結果（2026-12-10）:

| 音声プロセス | 親プロセス | 責任プロセス |
|---|---|---|
| `com.google.Chrome.helper` | — | Google Chrome（通常アプリ） |
| `com.brave.Browser.helper` | — | Brave（通常アプリ） |
| `com.apple.WebKit.GPU`（3つ動作中） | いずれも launchd（pid 1） | Safari／Google Drive（常駐アプリ）／WebThumbnailExtension |
| `com.apple.quicklook.QuickLookUIService` | — | Finder（通常アプリ） |

`com.apple.WebKit.GPU` は WebKit を使うアプリごとに1つ起動する XPC サービスで、名前ではどのアプリのものか区別できない。親プロセスも launchd なので、親をたどっても分からない。一方「責任プロセス」（そのプロセスの起動を引き起こしたアプリ）を引くと、正しく本体アプリが返る。

## Goals / Non-Goals

**Goals:**
- 本体とは別名のプロセスから音を出すアプリ（Safari）を、一覧づくりと音声取得の両方で本体アプリに結びつける。
- 同じ名前の共有プロセス（`com.apple.WebKit.GPU`）を、別のアプリのものと取り違えない。
- 既存の Chromium 系ブラウザ（Chrome・Brave）の動作を変えない。

**Non-Goals:**
- 一覧に出すアプリをブラウザに限定すること。一覧の条件（音を出している、Dock に出る通常のアプリ）は変えない。
- Firefox・Microsoft Edge での動作確認。同じ仕組みで動く見込みだが、本変更では確かめない。
- 字幕の開始後に新しく起動した補助プロセスの音を拾うこと（開始時点のプロセスだけを取得する現状のまま）。

## Decisions

### D1. 本体アプリの特定は「前方一致 → 責任プロセス → 親プロセス」の順に試す

音声プロセス1つについて、次の順に本体アプリ（Dock に出る通常のアプリ）を探し、最初に見つかったものに決める。どれでも見つからなければ、どのアプリにも属さないとして扱う。

```
 音声プロセス (bundle ID, pid)
   |
   +-- 1. bundle ID が通常アプリの ID と一致、または「<ID>.」で始まる   -> 最も長く一致したアプリ
   +-- 2. 責任プロセスの pid が通常アプリの pid                        -> そのアプリ
   +-- 3. 親プロセスを launchd の手前までたどり、通常アプリに当たる     -> そのアプリ
   |
   v
 見つからない -> どのアプリにも属さない（一覧に出さない・取得しない）
```

- **1. 前方一致を先に置く理由:** 非公開 API を使わず、今の Chrome・Brave の動作をそのまま保てる。責任プロセスが使えない環境でも、これまでどおり動く。
- **2. 責任プロセス:** XPC サービスとして起動する `com.apple.WebKit.GPU` は、親が launchd なので親をたどっても分からない。責任プロセスでだけ Safari に結びつく。
- **3. 親プロセス:** 公開 API で取れる保険。子プロセスとして音声プロセスを起動しつつ、責任を本体から外して起動するアプリ（Firefox がそうしている可能性がある）でも、親をたどれば本体に着く。たどる深さには上限（8段）を設け、pid 1 以下に達したら止める。
- **確認結果（タスク 1.1・4.1、2026-12-10）:** Safari を対象にすると、取得対象は `com.apple.WebKit.GPU`（Safari に結びつくもの1つ）と `com.apple.Safari` になり、Safari の音声が字幕として表示された。同時に動いていた他のアプリの `com.apple.WebKit.GPU` は取得対象に入らなかった。
- **共有プロセスの取り違え防止:** 段2・3で見つかったプロセスが通常アプリでなければ（Google Drive のような常駐アプリ、拡張機能など）、その音声プロセスはどのアプリにも属さないとする。`com.apple.WebKit.GPU` を名前で一律に Safari とみなすことはしない。

**代替案:**
- `com.apple.WebKit.GPU` を名前で Safari に対応づける: 調査で、Safari 以外のアプリの GPU プロセスが同時に動いていた。それらの音を Safari の音として拾ってしまうため不採用。
- プロセスの表示名（「Safari Graphics and Media」）で判定する: 言語設定で変わる表示名に頼ることになり、壊れやすいため不採用。
- ブラウザごとの対応表を持つ: 新しいブラウザが出るたびに更新が要るため不採用。

### D2. 結びつけの規則は純粋な関数にし、一覧づくりと音声取得で共有する

- 規則は、入力（音声プロセスの bundle ID と pid、通常アプリの一覧 `pid → (bundle ID, 名前)`、責任プロセスを引く関数、親プロセスを引く関数）から本体アプリを返す純粋な関数として、Infrastructure の `Audio/` に置く。OS への問い合わせは関数として外から渡すので、単体テストで任意のプロセス構成を再現できる。
- `CoreAudioAudioAppCatalog` と `AudioProcessList.objectIDs(of:)` は、どちらもこの関数で本体アプリを決める。一覧に出たアプリと、字幕開始時に音を取るプロセスの範囲が必ず一致する。
- pid やプロセスの親子関係は OS の都合なので、Domain / Application には置かない。内側の層と Port（`AudioAppCatalog`、`SpeechSource`）の形は変わらない。
- `objectIDs(of:)` は通常アプリの一覧を得るために `NSWorkspace` を読む。一覧づくりと同じく `MainActor` 上で読むので、`async` にする。

### D3. 責任プロセスは非公開関数を動的に呼ぶ

- `responsibility_get_pid_responsible_for_pid(pid)` を `dlsym` で引いて呼ぶ。録音許可の確認（`AudioCapturePermission`）と同じく、公開 API がないための措置である。
- 関数が見つからない、または負の値を返したときは、段2を飛ばして段3に進む。この場合 Safari は一覧に出なくなるが、ほかのアプリの動作は今と変わらない。
- 親プロセスは公開 API（`proc_pidinfo` の `PROC_PIDTBSDINFO`）で取る。

## Risks / Trade-offs

- [Safari の GPU プロセスを Tap しても音が取れない可能性] → 実装の最初に、Safari で再生しながら Tap と認識を通す確認を行う。取れなければ、Safari 対応をこの方法では行わないと判断し、change を見直す。
- [非公開関数が将来の macOS でなくなる・意味が変わる] → 段2を飛ばすだけで済むようにしてある（D3）。前方一致と親プロセスの段は公開情報だけで動く。
- [これまで出なかったアプリ（Mail、Finder のクイックルックなど）が一覧に出る] → 仕様（音を出しているアプリを選べる）どおりの動作として受け入れる。
- [Safari が字幕の実行中に GPU プロセスを作り直す] → 既存の「開始時のプロセスだけを取得する」制限と同じ。音が途切れたら、ユーザーが字幕を開始し直す。
- [一覧の更新（3秒ごと）で、音声プロセスごとに責任プロセスと親プロセスを引く負荷] → 対象は Core Audio に登録された数十のプロセスだけで、どれも軽いシステムコールなので問題にならない。

## 結合確認で見つかった既存の不具合

- 集約デバイスの基準（main sub-device）に「警告音の出力先」（`kAudioHardwarePropertyDefaultSystemOutputDevice`）を使っていた。この Mac では警告音の出力先が動いていない仮想デバイス（Jump Desktop Microphone）で、IOProc が一度も呼ばれず、どのアプリでも字幕が出なかった。アプリの音が実際に出る「既定の出力先」（`kAudioHardwarePropertyDefaultOutputDevice`）に改めた。
- 原因の切り分けに使ったログ（取得対象・Tap の形式・停止理由。音声の大きさはデバッグログ）は、今後の調査のために残す。

## Migration Plan

保存データの形は変わらない。以前選んだ対象アプリ（例: Google Chrome）は、そのまま使える。問題があれば変更を戻せば元の動作に戻る。
