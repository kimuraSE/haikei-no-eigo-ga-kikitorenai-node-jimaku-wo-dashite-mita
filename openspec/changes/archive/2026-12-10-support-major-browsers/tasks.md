## 1. Safari の音声が取れるかの確認

- [x] 1.1 Safari で英語の動画を再生し、Safari に結びつく `com.apple.WebKit.GPU` のプロセスだけを Tap して、音声バッファが届き英語の認識結果が出ることを確かめる（スクラッチの試験プログラムでは端末側に録音許可が要るため、許可済みの Kikijima.app で 4.1 と合わせて確かめた。結果は design.md の D1 に追記した）

## 2. 本体アプリを特定する規則

- [x] 2.1 音声プロセス・通常アプリの一覧・責任プロセスと親プロセスを引く関数から本体アプリを返す純粋な関数を `Infrastructure/Audio/` に作り、前方一致 → 責任プロセス → 親プロセスの順に試す（design D1・D2）。`InfrastructureTests` の既存の前方一致テストを、この関数のテストに置き換えて通す
- [x] 2.2 2.1 のテストに次の場面を加えて通す: Chromium の helper（前方一致で決まる）、`com.apple.WebKit.GPU` の責任プロセスが Safari、責任プロセスが常駐アプリ（属さない）、責任プロセスが使えず親が本体、親が launchd だけ（属さない）、親の連鎖が深すぎる（上限で止まる）
- [x] 2.3 責任プロセス（`responsibility_get_pid_responsible_for_pid` を `dlsym`）と親プロセス（`proc_pidinfo`）を引く関数を作り、関数が見つからないときは段2を飛ばすようにする（design D3）。`swift build` が通り、スクラッチで確かめた構成（Chrome・Brave・Safari）と同じ結びつけ結果になることを試験プログラムで確かめる

## 3. 一覧づくりと音声取得への組み込み

- [x] 3.1 `CoreAudioAudioAppCatalog` を 2.1 の関数で本体アプリを決めるよう改め、自分自身（Kikijima）と通常アプリ以外を除く既存の扱いを保つ。`swift test` が通ることを確かめる
- [x] 3.2 `AudioProcessList.objectIDs(of:)` を 2.1 の関数で選ぶよう改めて `async` にし、`TapSpeechSource` の呼び出しを合わせる。`swift test` と `./scripts/check-imports.sh` が通ることを確かめる

## 4. 結合確認

- [x] 4.1 アプリをビルドして起動し、Safari で再生すると一覧に Safari が出て、選んで字幕を開始すると Safari の音声が英日で表示されることを確かめる
- [x] 4.2 Google Chrome と Brave で、これまでどおり一覧に出て字幕が表示されることを確かめる
- [x] 4.3 Safari を対象に字幕を実行中に別のアプリ（例: ミュージック）で音声を流し、字幕に混ざらないことを確かめる

## 5. 結合確認で見つかった不具合

- [x] 5.1 集約デバイスの基準を「警告音の出力先」から「既定の出力先」に改める（警告音の出力先が動いていない仮想デバイスだと、どのアプリでも音声が届かなかった）。ビルドし、Safari・Chrome・Brave で字幕が出ることを確かめた
- [x] 5.2 取得対象のプロセス・Tap の形式・停止理由をログ（subsystem `app.kikijima`）に残し、届いた音声の大きさをデバッグログに残す。`swift test` と `./scripts/check-imports.sh` が通ることを確かめた
