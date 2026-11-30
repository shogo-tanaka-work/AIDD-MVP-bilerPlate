# docs目次

エージェントは最初にこのファイルを読み、作業に必要なファイルだけを開く。docsを追加・削除したらこの目次も更新する。

| ファイル | 内容 |
|---|---|
| [SPEC.md](SPEC.md) | MVPの仕様、技術スタック、リスク区分、デプロイ先と定常コスト、完了の定義 |
| [ARCH.md](ARCH.md) | アーキテクチャ判断（ADR）と現在のアーキテクチャ図 |
| [GITHUB_SETUP.md](GITHUB_SETUP.md) | GitHubリポジトリの初期設定と、deploy用の鍵・アカウントの扱い |

## 作成者と確認者

エージェントが書いた・更新したdocsには、先頭のfrontmatterに作成者と、人の確認者・確認日を分けて書く。`verified_by`が空のdocsは仕様の正本として扱わない。

```yaml
---
author: （作成者。エージェントならその名前）
verified_by: （確認した人。未確認なら空欄）
verified_at: （確認日 YYYY-MM-DD）
---
```
