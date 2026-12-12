---
name: db-performance
description: DBが原因の遅さを、計測→優先順位付け→実行計画の確認→修正→再計測の順で改善する。画面やAPIが遅いとき、スロークエリを直すとき、indexを足すか判断するときに使う。schema変更そのものの安全な流し方には使わない（`database-migrations`を使う）。製品ごとの構文は`postgres-patterns`・`mysql-patterns`・`prisma-patterns`を参照する。
---

# DB Performance

勘で直さない。計測して、効果の大きいところから直し、再計測で効果を確かめる。

## 使う場面

- 画面やAPIが遅く、DBが原因と疑われるとき
- スロークエリログやAPMに重いqueryが出ているとき
- indexを追加するか、queryを書き換えるかを判断するとき

## 使わない場面

- schema変更やbackfillの安全な流し方（`database-migrations`）
- DBが原因ではない遅さ（まず計測で切り分ける）

## 手順

1. **計測する** — APMかスロークエリログ（PostgreSQLなら`pg_stat_statements`）で、実際に遅いqueryを特定する。推測で直さない。ORMを使っているときは、実際に発行されるSQLを出力して確かめる。
2. **優先順位を付ける** — 1回の遅さではなく「合計時間（平均×回数）」で並べ、決済や主要導線など重要な画面を優先する。
3. **実行計画を見る** — `EXPLAIN`（必要なら`EXPLAIN ANALYZE`）で、全件走査（MySQLの`type=ALL`、PostgreSQLの`Seq Scan`）、使われていないindex（`key`が空）、見積もり行数の多さを確かめる。開発機の少ない行数では本番の計画は分からないので、本番相当のデータ量と分布で確かめる。
4. **直す** — 次の順で検討する。
   - ループ内queryをJOIN・`IN`・bulk操作へまとめる（`.agents/rules/data.md`）
   - 必要な列だけを取得し、一覧にはlimitを付ける
   - 条件と並び順に合うindexを足す
   - 深い`OFFSET`はkeyset（cursor）方式に変える
5. **再計測する** — 同じ条件で計測し、改善を数値で確かめる。改善しなければ変更を戻す。

## indexの判断

- queryを書いたら、条件の列を加工していないかを見る。列への関数適用、暗黙の型変換、照合順序の不一致、中間・後方一致の`LIKE`、複合indexの先頭列を飛ばした条件では、indexがあっても使われない。
- 等価比較の列を先に、範囲比較の列を後に並べた複合indexを検討する。
- indexは貼りすぎない。更新・挿入のたびにI/Oが増える。追加前に書き込み頻度を確かめ、使われていないindexは削除候補にする。AIのindex追加案は、本番の統計（選択率、似たindexの有無、書き込み負荷）で確かめてから採る。
- 本番の大きなtableへのindex追加は、ロックを避ける方法（PostgreSQLの`CREATE INDEX CONCURRENTLY`など）で`database-migrations`の手順に沿って流す。

## 実行計画の読み方

- 深い段から外側へ読み、まず2つを見る。推定行数と実際の行数の差（桁が違えば統計の古さか条件の書き方を疑う）と、内側の処理のループ回数（1回のつもりが行数分回っていないか）。
- `EXPLAIN ANALYZE`は文を実際に実行する。更新・削除の文に付けるときは、transactionの中で実行して確認後にROLLBACKする。
- 大量の挿入・削除の直後は統計を更新する（PostgreSQLなら`ANALYZE`）。古い統計のままだと、表をほぼ空とみなした計画が選ばれる。

## 報告

改善の報告には、対象query、計測方法、before / afterの数値、変えたこと、残った課題を書く。
