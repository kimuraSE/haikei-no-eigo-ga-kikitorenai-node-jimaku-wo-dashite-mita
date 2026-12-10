# app-installation Specification

## Purpose

アプリを決まった場所に入れ、固有のアイコンのクリックだけで起動できるようにする。コマンドでパスを指定して起動する手間をなくし、日常的に使えるアプリにする。

## Requirements

### Requirement: アプリ固有のアイコンを持つ
システムは、Kikijima 固有のアイコン（耳と字幕の線を組み合わせた絵）を持ち、Finder・Launchpad・Spotlight・Dock（ユーザーが置いた場合）でそのアイコンで表示されなければならない（SHALL）。メニューバーに出すアイコンは変えてはならない（MUST NOT）。

#### Scenario: 固有のアイコンで表示される
- **WHEN** インストールした Kikijima を Finder の「アプリケーション」や Launchpad で見る
- **THEN** macOS の汎用アイコンではなく、Kikijima 固有のアイコンが表示される

#### Scenario: メニューバーの表示は変わらない
- **WHEN** Kikijima を起動する
- **THEN** メニューバーには、これまでと同じ字幕のアイコンが表示される

### Requirement: 1 つのコマンドで /Applications に入れられる
システムは、1 つのコマンドでアプリをビルドして `/Applications` に入れる手段を提供しなければならない（SHALL）。すでに入っている場合は新しいものに置き換え、起動中であれば終了してから置き換えなければならない（SHALL）。

#### Scenario: 初めて入れる
- **WHEN** Kikijima が入っていない状態で、インストールのコマンドを実行する
- **THEN** `/Applications` に Kikijima が入り、Launchpad と Spotlight から見つけられる

#### Scenario: 起動中に入れ直す
- **WHEN** Kikijima が起動している状態で、インストールのコマンドを実行する
- **THEN** 起動中の Kikijima は終了し、`/Applications` の Kikijima が新しいものに置き換わる

### Requirement: アイコンのクリックで起動できる
システムは、`/Applications` に入れた Kikijima のアイコンをクリックするだけで起動し、メニューバーに常駐しなければならない（SHALL）。起動中にもう一度クリックしても、2 つ目が起動してはならない（MUST NOT）。

#### Scenario: クリックで起動する
- **WHEN** Kikijima が起動していない状態で、Launchpad・Finder・Spotlight のいずれかから Kikijima のアイコンをクリックする
- **THEN** Kikijima が起動してメニューバーにアイコンが出て、字幕を開始できる

#### Scenario: 起動中にもう一度クリックする
- **WHEN** Kikijima の起動中に、もう一度アイコンをクリックする
- **THEN** 2 つ目は起動せず、メニューバーのアイコンは 1 つのままである

### Requirement: 入れ直しても録音の許可を保つ
システムは、自分の証明書で署名している場合、入れ直した後も録音の許可を求め直してはならない（MUST NOT）。署名が ad-hoc の場合は、入れ直すたびに録音の許可が外れることを、インストールの時点で警告しなければならない（SHALL）。

#### Scenario: 自分の証明書で入れ直す
- **WHEN** 録音を許可済みの状態で、自分の証明書で署名したアプリを入れ直して字幕を開始する
- **THEN** 録音の許可を求められずに字幕が始まる

#### Scenario: ad-hoc 署名で入れる
- **WHEN** 自分の証明書を設定せずに（ad-hoc 署名で）インストールのコマンドを実行する
- **THEN** インストールは行われ、録音の許可が入れ直すたびに外れることと、自分の証明書で署名する方法が表示される
