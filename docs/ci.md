# main に上げたら、App Store Connect に届くまで

`.github/workflows/app-store.yml` が動く。

1. `main` に、アプリのファイルの変更が上がる(文書だけの変更では動かない)
2. GitHub の Mac(Xcode 27)で、配布用にビルドする
3. App Store 用に署名して、App Store Connect へ送る
4. 十数分ほどで TestFlight に出る

**一般への公開は自動ではしない。** 審査に出すのと公開は、App Store Connect で人が押す。

鍵がそろうまでは2までで止まり、ビルドが通るかの確認だけをする。失敗にはならない。

## はじめに1回だけ用意するもの

1. [Apple Developer Program](https://developer.apple.com/programs/enroll/) に登録する(年99ドル)。無料の個人チームでは送れない
2. Xcode の Signing & Capabilities で、登録したチームを選んで1回ビルドする。App ID と App Group が登録される
3. [App Store Connect](https://appstoreconnect.apple.com/apps) で新しいアプリを作る。名前は「君の決意」、バンドルIDは `io.github.takuto277.asaichimai`、SKU は好きな文字
4. App Store Connect の「ユーザとアクセス」→「統合」→「App Store Connect API」で、チームキーを作る。役割は **Admin**(配布用の証明書を Apple 側で作って署名するため)。`.p8` のファイルは1回しかダウンロードできない
5. GitHub の [Settings → Secrets and variables → Actions](https://github.com/takuto277/asa-ichimai/settings/secrets/actions) に、4つ登録する

| 名前 | 中身 |
|---|---|
| `ASC_KEY_ID` | キーID |
| `ASC_ISSUER_ID` | Issuer ID |
| `ASC_KEY_P8` | `.p8` ファイルの中身を全部(`-----BEGIN` の行から `-----END` の行まで) |
| `APPLE_TEAM_ID` | チームID([メンバーシップ](https://developer.apple.com/account#MembershipDetailsCard)にある10文字) |

`.p8` とその中身は、リポジトリやチャットに貼らない。

そろったら、Actions の「App Store Connect」を開き、「Run workflow」で1回試す。

## 番号

- ビルド番号は、CI が動いた回数から自動で付ける(例: `12.1`)。手で増やさなくてよい
- バージョン(`MARKETING_VERSION`)は手で上げる。公開したあとは、前と同じバージョンでは送れない

## 決めたこと

- 鍵を使うのは `main` に上げたときと、手で動かしたときだけ。ほかの人のプルリクエストでは動かない
- 署名は送るときに1回だけ。ビルドのたびに開発用の証明書が増えて、上限に当たるのを防ぐ
