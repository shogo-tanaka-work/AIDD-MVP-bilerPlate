# ライブラリとネイティブ機能の対応表

依存を追加する前に、プラットフォームが同じ問題をすでに解いていないかを確かめる。`.agents/rules/code-design.md`の「最小実装の判断順」の4段目で使う。

対応状況はブラウザや実行環境のversionで変わる。採用前に、`docs/01_仕様/仕様.md`で宣言した対応ブラウザの基準に入っているかを確かめ、入っていなければ代替処理を用意するかライブラリを使う。

## ブラウザ（HTML・CSS）

| 必要だと思うもの | すでにあるもの |
|---|---|
| 日付ピッカー | `<input type="date">`、`<input type="datetime-local">` |
| カラーピッカー | `<input type="color">` |
| モーダル・ダイアログ | `<dialog>`と`showModal()` |
| アコーディオン・折りたたみ | `<details>`と`<summary>` |
| 入力候補（オートコンプリート） | `<input list>`と`<datalist>` |
| フォームの検証 | `required`、`pattern`、`min` / `max`、`type="email"`などの制約検証 |
| 画像の遅延読み込み | `<img loading="lazy">` |
| スクロール追従ヘッダー | `position: sticky` |
| スムーズスクロール | `scroll-behavior: smooth` |

## JavaScript（ブラウザとNode.js）

| 必要だと思うもの | すでにあるもの |
|---|---|
| deep clone（`cloneDeep`） | `structuredClone()` |
| UUIDの生成 | `crypto.randomUUID()` |
| 日付・数値・通貨の整形 | `Intl.DateTimeFormat`、`Intl.NumberFormat` |
| 相対時刻（「3分前」） | `Intl.RelativeTimeFormat` |
| query stringの組み立て・解析 | `URLSearchParams`、`URL` |
| HTTP clientとtimeout | `fetch`と`AbortSignal.timeout()` |

## 使わないほうがよい場面

- 対応ブラウザの基準に入っていない機能を、代替処理なしで使う
- 見た目やアクセシビリティの要件をネイティブ要素で満たせないのに、無理に使う
- 導入済みの依存がすでに同じ機能を提供していて、混在させると挙動がそろわない
