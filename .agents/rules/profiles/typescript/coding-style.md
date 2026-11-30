---
paths:
  - "**/*.ts"
  - "**/*.tsx"
  - "**/*.mts"
  - "**/*.cts"
---

# TypeScript coding style

- `strict: true`と`noUncheckedIndexedAccess`など、最も厳しい型検査設定を既定にする。
- application codeで`any`を使わず、外部入力は`unknown`から検証して型を狭める。
- exported function、共有model、component propsの型を明示する。
- 型だけのimportは`import type`を使う。
- 型assertionは検証済みの境界へ限定し、二重assertionとnon-null assertionの重ね掛けを避ける。
- やむを得ない`any`、型assertion、`@ts-expect-error`、lint無効化コメントには理由のコメントを付ける。
- 引数が増えた関数は名前付きobjectを検討し、boolean flagで複数の振る舞いを切り替えない。
- immutable updateと純粋関数を優先する。
- `catch`値は`unknown`として扱い、安全にnarrowingする。
