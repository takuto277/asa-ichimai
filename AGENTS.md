# AIエージェント向けの作業ルール

「君の決意」は、新年の目標を毎日1秒で報告し、1年続けるための iOS アプリ。SwiftUI と WidgetKit だけで作り、外部ライブラリもサーバーも使っていない。

**先に読む**: [README.md](README.md)(機能) → [docs/design.md](docs/design.md)(設計の理由、判定の決まり、やめた機能)。変えたい所が design.md に書いてあるなら、理由を読んでから変える。

画面の文字、コメント、ドキュメント、コミットは日本語で書く。

## 進め方

- `main` に直接入れない。ブランチを作り、プルリクエストを出す。`main` に入れただけでは配布されない
- **`master` は TestFlight へ送る専用。上げるたびに CI がビルドして送る。** 頼まれたときだけ、`main` の内容をそのまま上げる(`docs/ci.md`)。`master` で直接直さない
- 1つのプルリクエストは、1つの目的にしぼる。頼まれていない作り直しを混ぜない
- 見た目を変えたら、前と後のスクリーンショットをプルリクエストに付ける
- 機能や決まりを変えたら、README.md と docs/design.md も同じプルリクエストで直す
- 確かめていないことは「未確認」と書く

## 守ること

### 設計

- 毎日の報告は1回押すだけ。「きょう」の画面に物を増やさない
- 連続記録、仲間、ランキング、ポイントは入れない。休んだ人を責める言葉や表示も入れない
- 光と、キャラの育ちは、休んでも減らさない(キャラが元日に育ち直すのは決まりどおり)
- 広告を置いてよいのは「1年」のいちばん下だけ。いまは枠だけで、配信はしていない
- 記録と写真は端末の外に出さない。通信、解析、ログインを足すなら、先に相談する(プライバシーポリシーと審査の申告も変わる)

### 使っている人の記録

ここを壊すと、使っている人の1年の記録が消える。

- 変えないもの: bundle id `io.github.takuto277.asaichimai`(ウィジェットは `.widget`)、App Group `group.io.github.takuto277.asaichimai`、保存の名前 `goals.v2` と `settings.v1`、日付の書き方 `2027-01-31`。名前が「asaichimai」なのは昔の名残で、直さない
- `Goal` と `Settings` に項目を足すときは、必ず省略できる形(`Optional`)にする。前の版のデータに無い項目があると、全体が読めなくなる
- 保存している enum の値(`だるま`、`年輪`、`30日` など、`rawValue` の日本語)は変えない。画面の言い方だけ変えたいときは、表示用の名前を別に作る
- アプリとウィジェットは、同じ記録を読み書きする。`AppStore` で書きかえる前には `reload()` を呼ぶ
- `Shared.Basics` は、`Settings` のうちウィジェットと通知で使う分。該当する項目を変えたら両方直す

### 見た目

- iOS 標準のリキッドグラスを使う。対応は iOS 26 以上
- 絵は、だるまと同じ、丸くやわらかい立体の絵柄でそろえる。絵の中に文字を入れない。実在のキャラやブランドに似せない
- 押せるものは44pt以上。読み上げの名前を付け、「視差効果を減らす」と大きい文字でも崩れないようにする

### 公開リポジトリ

- 鍵、証明書、個人の写真、メールアドレス、開発チームのIDを入れない
- `project.pbxproj` は、Xcode で開発チームを選ぶと書きかわる。その分はコミットしない

## コードの地図

`AsaIchimai/`(アプリ)

| ファイル | 役割 |
|---|---|
| `AsaIchimaiApp.swift` | 入口と、「きょう」「1年」の2つのタブ |
| `AppStore.swift` | 目標と設定の読み書き、答えの記録、見本データ |
| `AppDelegate.swift` | 通知を長押しして答えたときの受け取り |
| `TodayView.swift` | 「きょう」。答えるボタン、答え忘れ、期間が終わった結果 |
| `YearView.swift` | 「1年」。いまの調子、見直しの案内、目標の一覧、広告の枠 |
| `PlanView.swift` | 目標の組み立て(初回の小さな決意 / 選ぶ → ペースを決める) |
| `StarterGoal.swift` | 初回に提案する具体的な小さな目標の3候補 |
| `ReviseView.swift` | 目標の詳細と見直し案、設定画面 |
| `GuideView.swift` | はじめて開いたときの案内 |
| `MonthView.swift` | 月のふりかえりと、共有する画像 |
| `Light.swift` `Japan.swift` | 1年の光の形。日本列島の海岸線 |
| `PhotoLight.swift` `PhotoSpots.swift` | 写真を使った1年の光 |
| `BuddyView.swift` `Flight.swift` | キャラと、「できた」から飛ぶ光 |
| `Scenery.swift` | 季節の背景と舞う花。共通のガラスの枠とボタンの見た目 |
| `IconPicker.swift` | 目標のアイコン選び |
| `Sample.swift` | 見本モード(Debug だけ) |

`Shared/`(アプリとウィジェットの両方)

| ファイル | 役割 |
|---|---|
| `Goal.swift` | 目標の形と、回数・達成率・状態の計算。判定の決まりはここ |
| `Shared.swift` | App Group への保存と、ウィジェットの「できた」 |
| `GoalStorage.swift` | 目標と設定のJSONを排他・原子的に保存、旧版移行、古い回答の検証と通知の再調整 |
| `Reminder.swift` | 「やった？」の通知の予約 |
| `Theme.swift` | 季節の切り替え |
| `Buddy.swift` | キャラの種類と育つ段階 |
| `GoalIcon.swift` | 絵文字とアイコンの絵の対応 |

`AsaIchimaiWidget/TodayWidget.swift` がウィジェット。新しいファイルは、フォルダに置けば自動でプロジェクトに入る。`Shared/` の画像は、アプリとウィジェットの両方の `Assets.xcassets` に入れる。

## 確かめ方

報告・通知の計算と目標の共有保存は `bash Tests/run.sh` で自動テストする。PRでは配布しない GitHub ホストのテストCIも実行する。変えたら、ビルドと画面で確かめる。Xcode 27.1 を使う。

```bash
xcodebuild -project AsaIchimai.xcodeproj -scheme AsaIchimai -destination "generic/platform=iOS Simulator" -derivedDataPath build build
```

配布版だけで失敗することがあるので、`-configuration Release` でも通す。

シミュレータに入れて、見本データで開く。`-demo` を付けると、本当の記録は読まず、変えない。

```bash
xcrun simctl install booted build/Build/Products/Debug-iphonesimulator/AsaIchimai.app
xcrun simctl launch --terminate-running-process booted io.github.takuto277.asaichimai -demo
```

`-demo` に足せる引数:

| 引数 | 見られるもの |
|---|---|
| `-tab 1` | 「1年」 |
| `-tab 1 -goal 2` | 2つ目の目標の詳細 |
| `-tab 1 -light 日本列島 -tint 金` | 光の形と色 |
| `-days 350` | その日数だけ続けた見本 |
| `-forgot` / `-finished` / `-new` | 答え忘れ / 期間が終わった目標 / 始めたばかり |
| `-buddy ふくろう -lights 39` | キャラと、育ち具合 |
| `-guide 1` | はじめの案内(1〜3ページ目) |
| `-tab 1 -review 1` | 月のふりかえり |
| `-month 12 -day 24 -hour 21` | その日と時刻の背景(日付の表示は変わらない) |

計算や保存を変えたときは、次も見る。

- 12月31日と元日、月末、曜日を決めた目標、期間の終わりの日
- 前の版で保存した記録が、そのまま読めるか
- アプリとウィジェットのどちらで答えても、もう片方に反映されるか
