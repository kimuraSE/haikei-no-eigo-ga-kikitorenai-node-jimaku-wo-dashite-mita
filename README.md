# 背景の英語が聞き取れないので字幕を出してみた（Kikijima）

<p align="center">
  <img src="App/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="128" height="128" alt="Kikijima のアイコン">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/macOS-26%2B-000000?logo=apple&logoColor=white" alt="macOS 26 以上">
  <img src="https://img.shields.io/badge/UI-SwiftUI%20%2B%20AppKit-0D96F6" alt="SwiftUI + AppKit">
  <img src="https://img.shields.io/badge/%E9%9F%B3%E5%A3%B0%E8%AA%8D%E8%AD%98%E3%83%BB%E7%BF%BB%E8%A8%B3-%E7%AB%AF%E6%9C%AB%E5%86%85-2E8B57" alt="音声認識・翻訳は端末内">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-yellow" alt="MIT ライセンス"></a>
</p>

作業中に背面で流している英語の音声（YouTube のポッドキャストなど）を、Mac の中で文字に起こして翻訳し、
画面の最前面に英語と日本語の二段の字幕で表示するメニューバーアプリです。

字幕は、画面の好きな位置に置ける半透明の枠に出ます。上に認識した英文、その下に日本語訳が並び、直前の文も少し残ります。

## できること

- 選んだアプリ（Safari・Chrome・Firefox などのブラウザや、音声を再生しているほかのアプリ）の音声だけを字幕にする
- 英語の字幕と日本語訳を二段で表示する（直前の文も少し残る）
- 字幕の枠はドラッグで好きな位置に置ける。作業中のアプリのフォーカスは奪わない
- 日本語訳の表示・非表示を、メニューかショートカット（既定は ⌥⌘J）で切り替える
- 音声認識も翻訳も Mac の中だけで行う。API キーもインターネットへの送信もいらない

## 必要な環境

- macOS 26 以上（Apple シリコン、Intel のどちらでも動きます）
- 初回に、英語の音声認識モデルと英語→日本語の翻訳モデルのダウンロード（macOS が行います）

## 入れ方

1. [Releases](https://github.com/kimuraSE/haikei-no-eigo-ga-kikitorenai-node-jimaku-wo-dashite-mita/releases) から
   最新の `Kikijima-<版>.zip` をダウンロードして展開します。
2. 中の `Kikijima.app` を「アプリケーション」フォルダに移します。

### 初めて開くとき

Kikijima は Apple の公証を受けていないため、初めて開くときだけ macOS に止められます。次の手順で開いてください（2 回目からは普通に開けます）。

1. 「アプリケーション」フォルダの Kikijima をダブルクリックします。「開けません」という確認が出たら「完了」を押します。
2. 「システム設定」>「プライバシーとセキュリティ」を開き、下のほうにある Kikijima の項目で「このまま開く」を押します。
3. もう一度確認が出たら「このまま開く」を押し、Mac のパスワードなどで認証します。

## 使い方

1. メニューバーの字幕のアイコンを押し、「対象アプリ」から字幕にしたいアプリを選びます（音声を再生中のアプリが並びます）。
2. 「字幕を開始」を押します。初回は、録音の許可と言語モデルのダウンロードを確認されます（下の「必要な許可」）。
3. 字幕の枠が出たら、ドラッグして好きな位置に置きます。位置は次回も使われます。
4. 止めるときは、メニューから「字幕を停止」を押します。

日本語訳の表示・非表示は、メニューの「日本語訳を表示」か、ショートカット（既定は ⌥⌘J）で切り替えます。ショートカットはメニューの「設定…」で変えられます。

## 必要な許可

- **画面とシステムオーディオの録音**: 他のアプリが再生している音声を取得するために使います。
  「システム設定」>「プライバシーとセキュリティ」>「画面とシステムオーディオの録音」の「システムオーディオ録音のみ」で Kikijima を許可してください。
- **言語モデルのダウンロード**: 英語の音声認識モデルと、英語→日本語の翻訳モデルです。ダウンロードは macOS が行い、以後はオフラインでも使えます。
  翻訳モデルをダウンロードしない場合は、英語だけの字幕になります。

## プライバシー

- 取得した音声と字幕の文章（英文と訳）は、Mac の外に送りません。
- 音声も字幕の文章も、ファイル・設定・ログのどこにも保存しません。字幕を止めると、メモリからも消します。
- 保存するのは、字幕の位置、日本語訳の表示の有無、対象アプリの 3 つの設定だけです。

## 制限

- 字幕にできるのは英語の音声だけです。翻訳は英語→日本語だけです。
- 認識と翻訳の精度は、macOS の音声認識と翻訳の機能に依存します。
- 選んだアプリの音声全体を字幕にするため、同じアプリで複数のタブやウィンドウが音を出していると、それらが混ざります。

## ソースからビルドする

Xcode 26 以上（macOS 26 SDK）が必要です。

```sh
git clone https://github.com/kimuraSE/haikei-no-eigo-ga-kikitorenai-node-jimaku-wo-dashite-mita.git
cd haikei-no-eigo-ga-kikitorenai-node-jimaku-wo-dashite-mita
./scripts/install.sh
```

`scripts/install.sh` は、Release でビルドしたアプリを `/Applications` に入れます。
既定の署名（ad-hoc）は、ビルドのたびに変わります。そのため入れ直すたびに、録音の許可を与え直す必要があります。
自分の証明書で署名する方法は `Config/Kikijima.xcconfig` のコメントを参照してください。

開発の進め方（構成、テスト、仕様）は [AGENTS.md](AGENTS.md) と `openspec/` にまとめています。

## ライセンス

[MIT](LICENSE)

## 謝辞

- グローバルショートカットに [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts)（MIT）を使っています。著作権表示は [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) にあります。
- アプリのアイコンは、Google の画像生成 AI で作った画像をもとにしています。
