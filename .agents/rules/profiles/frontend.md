# Frontend profile

- UI変更前にプロジェクト固有のdesign正本を確認する。存在しなければ既存UIを基準にする。
- 色・余白・文字組みはdesign tokenの値（カラーコード、数値）で指定し、形容詞だけで指示・実装しない。
- 対応ブラウザの基準（例: BaselineのWidely available）を`docs/01_仕様/仕様.md`で宣言し、その範囲の標準HTML・CSS機能をJavaScriptより優先する。基準より新しい機能を使うときは代替処理を入れる。
- componentは表示責務を中心にし、data取得と副作用をhookまたはadapterへ隔離する。
- stateを必要最小限にし、導出値を重複保存しない。
- semantic HTMLとkeyboard操作を先に満たし、ARIAはnative要素で表せない場合に使う。
- loading、empty、error、権限不足、disabled、focus状態を設計する。
- 解約・退会・通知の停止は、登録と同じ手数と見つけやすさで作る。引き止めの確認で利用者を責める文言や、最初からチェックの入った追加購入を置かない。
- viewport幅だけを理由に重要な情報や操作を消さず、ページ全体の不要な横scrollを防ぐ。
- 未検証のHTMLやURLを描画しない。
- 外部CDNからscriptを読み込まず、依存はbundleする。やむを得ず読み込むときはversionを固定してSRI（`integrity`属性）を付ける。
- CSPを既定で設定し、`script-src`と`connect-src`を許可リストにする。
- Cookieの同意UIを付ける前に、使うCookieと外部タグを棚卸しして必須か追跡用かに分け、不要な外部タグを貼らない。同意UIでは拒否を同意と同じ手間で選べるようにする。
- testはaccessible roleと利用者操作を優先し、実装詳細に依存しない。
