---
name: backend-patterns
description: Node.js、Express、Next.js API routeのためのbackendアーキテクチャパターン、API設計、database最適化、server-sideのベストプラクティス。Node.js、Express、Next.jsのAPI routeとそのdata accessを実装・レビューするときに使う。
metadata:
  origin: ECC
---

# Backend開発パターン

スケールするserver-sideアプリケーションのためのbackendアーキテクチャパターン。判断基準を本文に置き、実装例は`references/`に分ける。

## 適用する場面

- REST・GraphQLのAPI endpointを設計するとき
- repository、service、controller層を実装するとき
- database queryを最適化するとき（N+1、index、connection pooling）
- cacheを追加するとき（Redis、in-memory、HTTP cache header）
- background jobや非同期処理を構築するとき
- APIのエラー処理とvalidationを構造化するとき
- middlewareを実装するとき（認証、logging、rate limiting）

## 判断基準

副作用の境界寄せ、エラーの文脈付与、入力検証、認可の強制、秘密値の扱い、N+1・原子的な更新・短いtransactionは常時ロードされる`.agents/rules/`（code-design / data / error-handling / security / secrets）に従う。ここではbackend固有の判断だけを扱う。

### 層の分離

- Route/Controllerは入力取得・検証・Service呼び出し・response変換に限定する。
- 業務ロジックはServiceに置き、data accessはRepository interfaceの背後に隠す。Serviceは具象DBクライアントを直接触らない。
- 横断関心（認証、logging、rate limiting）はmiddlewareまたは高階関数でhandlerをラップする。
- URLはリソース名詞ベースにし、filter・sort・paginationはquery parameterで表す。HTTP契約の詳細は`api-design` skillに従う。

### Data access

- 必要なカラムだけをselectし、一覧queryには必ずlimitを付ける。
- ループ内でqueryを発行しない。IDを集めて一括取得し、Mapで結合する。
- 複数テーブルへの書き込みはtransaction（DB関数・RPC）で原子性を保証する。
- 在庫・予約枠・残高など同時更新で壊れる値は、読んでから書く2段階にせず、条件付きUPDATE（`UPDATE ... SET stock = stock - 1 WHERE id = ? AND stock >= 1`の更新件数で判定）、一意制約、行ロックで守る。
- cacheはRepositoryをラップするdecoratorとして実装し、TTLとinvalidation経路をセットで設計する。cache miss時のみDBへ行く（cache-aside）。

### ロック方式の選択

| 状況 | 選択 |
|---|---|
| 厳密さが要る短い更新（残り1個の在庫、残高） | 悲観ロック（`SELECT ... FOR UPDATE`）か条件付きUPDATE |
| 人が長時間編集するリソース（記事、設定画面） | `version`列による楽観ロックで競合を検知し、どちらを採るかを利用者に選ばせる |
| 本人しか更新しないデータ（自分のプロフィール） | ロックを入れない |

画面が全項目を送ると、別々の項目を直しただけでも後から保存した側が上書きする。変更した項目だけを送れば多くの競合は起きない。楽観ロックで保存を止めるときは、入力内容を保ったまま相手の変更との差分を見せる。確認は2つのブラウザで同じ記録を開き、順に保存して行う。

### 冪等性と取り消せない副作用

- 課金・注文・外部送信など状態を変えるPOSTはIdempotency-Keyを受け付ける。キーと結果は本処理と同じtransactionで保存し、同じキーが来たら保存した結果を返す。処理中なら`409`を返す。
- メール・通知・外部APIへの書き込みなど取り消せない副作用は、DBの確定後に送信済みフラグやoutbox tableを使って1回だけ実行する。transactionの中で直接送らない。
- job、webhook受信、queue処理は重複して届く前提で、受け手の側でイベントIDなどにより重複を排除する。
- webhookは送信元ごとに署名またはtokenを検証してからpayloadを使う。送信元ごとの違い（形式、検証方法）はadapterに閉じ込める。

### エラー処理と再試行

- HTTP status code付きの`ApiError`とvalidation errorの変換を、1つのerror handlerに集約する。
- 外部呼び出しの再試行は指数バックオフで上限回数を設け、冪等な操作にだけ適用する。

### 認証・認可・rate limiting

- token検証（認証）と権限判定（認可）を別関数に分け、認可はhandlerをラップする高階関数で強制する。roleと権限の対応は1つの定数に集約する。
- rate limitingは共有store（Redis、gateway、プラットフォーム標準のlimiter）で行う。プロセスごとのin-memory counterはdeployでリセットされ、replica間で分断され、serverlessではfail openになるため本番で使わない。悪用ケースのレビューは`security-review`を使う。

### Background jobとlogging

- 時間のかかる処理はqueueへ積み、request handlerはjob受付だけを返す。本番は永続queue（DB、Redis、マネージドqueue）を使い、in-memory queueは開発・検証用途に留める。
- ログは1行1JSONの構造化ログにし、requestIdで一連の処理を追えるようにする。
- 定期処理・バッチは、先行処理の成功を確かめてから後続を起動し、失敗したら後続を止めて通知し、途中から冪等に再実行できるようにする。cronは時刻に起動するだけで成否を見ないため、成否の検知と通知を別に用意し、いつ何が実行されどう終わったかを記録する。

## チェックリスト

- [ ] Route/Controllerに業務ロジックやSQLが漏れていない
- [ ] RepositoryがinterfaceでServiceから分離されている
- [ ] 一覧queryにlimitと必要カラムの指定がある
- [ ] ループ内query・ループ内awaitによるN+1が無い
- [ ] 複数テーブル更新がtransactionで包まれている
- [ ] 同時更新で壊れる値が原子的に守られている
- [ ] 状態を変えるPOSTがIdempotency-Keyを受け付け、取り消せない副作用が1回だけ実行される
- [ ] cacheにTTLとinvalidation経路がある
- [ ] error handlerが集約され、500で内部詳細を返さない
- [ ] 認可がhandler境界で強制されている
- [ ] rate limitingが共有storeで動く
- [ ] ログが構造化され、requestIdを持つ

## 参照

- [references/layering.md](references/layering.md) — RESTful構造、Repository・Service・Middlewareの実装例
- [references/data-access.md](references/data-access.md) — query最適化、N+1回避、transaction、Redis cache層とcache-aside
- [references/error-handling.md](references/error-handling.md) — 集約error handlerと指数バックオフ再試行
- [references/auth.md](references/auth.md) — JWT検証とロールベースアクセス制御
- [references/jobs-and-logging.md](references/jobs-and-logging.md) — queueによる非同期処理と構造化logging
