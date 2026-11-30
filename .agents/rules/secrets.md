# 秘密情報

- `.env`、`.env.*`、秘密鍵、credentialsファイルを読まない・検索しない・表示しない。
- 設定確認には`.env.example`、schema、変数名だけを使う。
- 秘密値をコード、Git管理設定、DB、KV、ログ、例外、APIレスポンスへ平文保存しない。
- 本番の秘密値は実行基盤のSecrets機能またはSecret Managerへ保存する。
- client bundleへ公開される環境変数prefixを秘密値に使わない。
- 設定不足時に認証や検証を迂回しない。
- deploy用token、hostingやCIのアカウントは書き込み権限そのものが攻撃面になる。MFAを必須にし、権限を最小にし、保管場所を`docs/`に記録する。
- エージェントやツールに渡す認証情報は、専用アカウントの最小権限tokenにする。個人のログインCookieを渡さない。認証情報を含む設定ファイルは所有者だけが読める権限（600）で保存する。
- git worktreeへ秘密ファイルを渡すときは、`git-workflow` skillの`worktree.sh`でだけコピーする。対象は人が`.worktreeinclude`に書いたpathに限り、コピー先はgitに無視されるpath・権限600とし、worktreeの削除時に消す。
- 漏えいの可能性がある値は再掲せず、失効・ローテーション・影響確認を行う。
