## 1. 停止したら字幕の本文を消す

- [x] 1.1 `CaptionSession` の停止の経路（`stop()` と `finishRunning`）で、字幕の内容（確定文・訳・認識途中の文）を空にして表示側へ渡す。`CaptionSessionTests` に「stop で字幕の内容が空になって表示側に渡る」「対象アプリの終了で止まったときも空になる」を加え、既存の「停止後にもう一度開始すると、前の字幕は消えて新しく始まる」と合わせて `swift test --filter ApplicationTests` が通ることを確かめる
- [x] 1.2 Presentation が空の内容を受け取ると字幕の行が空になることを `CaptionPresenterTests` で確かめ、`swift test` と `./scripts/check-imports.sh` が通ることを確かめる

## 2. 保存とログの点検

- [x] 2.1 `AppSettings` と `UserDefaultsSettingsStore` が本文を含まないこと、`CaptureLog` のログ（Infrastructure の全ログ呼び出し）が本文を出していないことを、`grep` でログ呼び出しと保存処理を洗い出して確かめる。本文を出している箇所があれば直す

## 3. 結合確認

- [x] 3.1 アプリで字幕を表示して停止し、もう一度開始したときに前の文が出ないことを確かめる
- [x] 3.2 字幕の実行中に `/usr/bin/log show --last 5m --predicate 'subsystem == "app.kikijima"'` でログを確かめ、英文や訳が出ていないこと、`defaults read app.kikijima.Kikijima app.kikijima.settings` に本文が含まれないことを確かめる
