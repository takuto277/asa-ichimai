# master に上げたら、App Store Connect に届くまで

`main` は開発用、`master` は TestFlight へ送る用。`master` に上げるたびに `.github/workflows/app-store.yml` が動く。`main` に入れただけでは送られない。

送るときは、`main` の内容をそのまま `master` に上げる。

```bash
git fetch origin && git push origin origin/main:master
```

1. `master` に変更が上がる(文書だけの変更でも動く)
2. GitHub の Mac(Xcode 27)で、配布用にビルドする
3. App Store 用に署名して、App Store Connect へ送る
4. 十数分ほどで TestFlight に出る

**一般への公開は自動ではしない。** 審査に出すのと公開は、App Store Connect で人が押す。

鍵がそろうまでは2までで止まり、ビルドが通るかの確認だけをする。失敗にはならない。

## はじめに1回だけ用意するもの

無料のアプリでも、App Store Connect の「契約」で有料アプリ契約の最新版に同意していないと、1 でアプリを作れない。4 は、先に「アクセス権をリクエスト」が要る。

署名は **p12(証明書と秘密鍵)とプロファイル**、送るときの本人確認だけ **p8** を使う。

1. **アプリ**: [App Store Connect](https://appstoreconnect.apple.com/apps) で新しいアプリを作る。名前は「君の決意」、バンドルIDは `io.github.takuto277.asaichimai`
2. **p12**: Xcode の Settings → Accounts → チームを選ぶ → Manage Certificates → 左下の「+」→ Apple Distribution。できた証明書を右クリックして Export し、パスワードを付けて保存する
3. **プロファイル2つ**: [Profiles](https://developer.apple.com/account/resources/profiles/list) の「+」→ Distribution の App Store Connect。2 の証明書を選び、アプリ用(`io.github.takuto277.asaichimai`)とウィジェット用(`…asaichimai.widget`)を1つずつ作って保存する
4. **p8**: App Store Connect の [APIキー](https://appstoreconnect.apple.com/access/integrations/api) でチームキーを作る。役割は **App Manager** でよい。ダウンロードは1回だけ
5. GitHub の [Secrets](https://github.com/takuto277/asa-ichimai/settings/secrets/actions) に7つ登録する

| 名前 | 中身 |
|---|---|
| `DIST_P12` | p12 を文字にしたもの(下のコマンド) |
| `DIST_P12_PASSWORD` | p12 に付けたパスワード |
| `PROFILE_APP` | アプリ用のプロファイルを文字にしたもの |
| `PROFILE_WIDGET` | ウィジェット用のプロファイルを文字にしたもの |
| `ASC_KEY_ID` | p8 のキーID |
| `ASC_ISSUER_ID` | Issuer ID |
| `ASC_KEY_P8` | p8 の中身を全部(BEGIN の行から END の行まで。文字にする必要はない) |

p12 とプロファイルは、次のコマンドで文字にしてコピーし、そのまま貼る。

```bash
base64 -i ファイルの場所 | pbcopy
```

鍵のファイルも中身も、リポジトリやチャットには置かない。

そろったら、Actions の「App Store Connect」を開き、「Run workflow」でブランチに `master` を選び、1回試す。

## 1年ごとの更新

証明書とプロファイルは約1年で切れる。期限は CI の記録に出る。切れる前に 2 と 3 をやり直し、`DIST_P12`、`DIST_P12_PASSWORD`、`PROFILE_APP`、`PROFILE_WIDGET` を入れ替える。p8 に期限はない。使わなくなったら App Store Connect で無効にする。

## 番号

- ビルド番号は、CI が動いた回数から自動で付ける(例: `12.1`)。手で増やさなくてよい
- バージョン(`MARKETING_VERSION`)は手で上げる。公開したあとは、前と同じバージョンでは送れない

## 決めたこと

- 鍵を使うのは `master` に上げたときと、`master` を選んで手で動かしたときだけ。ほかの人のプルリクエストでは動かない
- 署名は p12 とプロファイルで行う。p8 で自動署名もできるが、証明書を作れる強い権限(Admin)が要るので、送るだけの権限にとどめる
- 署名は送るときに1回だけ
