#!/usr/bin/env bash
# タスクごとのgit worktreeを作成・削除する。
#
#   worktree.sh add <task> [base]   ../<repo>-<task> にfeature/<task>ブランチのworktreeを作る
#   worktree.sh remove <task>       コピーした秘密ファイルを消してからworktreeとブランチを削除する
#
# 秘密ファイルは、人が.worktreeincludeに1行1pathで書いたものだけをコピーする。
# - 中身を表示・ログ出力しない（ファイル名だけを出す）
# - コピー先がgitに無視されるpathでなければコピーしない
# - コピー先の権限を600にする
# 依存のinstallはlockfileから判定する。--no-installで省略できる。

set -euo pipefail

usage() {
  sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
  exit 2
}

[ $# -ge 2 ] || usage
ACTION="$1"
TASK="$2"
shift 2

INSTALL=1
BASE=""
for arg in "$@"; do
  case "$arg" in
    --no-install) INSTALL=0 ;;
    -*) echo "未対応のoptionです: $arg" >&2; exit 2 ;;
    *) BASE="$arg" ;;
  esac
done

if ! [[ "$TASK" =~ ^[a-z0-9][a-z0-9._-]*$ ]]; then
  echo "task名は英小文字・数字・. _ -だけで指定してください: $TASK" >&2
  exit 2
fi

ROOT="$(git rev-parse --show-toplevel)"
# 既存のworktreeから呼ばれても、主worktreeを基準にする。
MAIN_ROOT="$(git -C "$ROOT" worktree list --porcelain | sed -n '1s/^worktree //p')"
REPO_NAME="$(basename "$MAIN_ROOT")"
TARGET="$(dirname "$MAIN_ROOT")/$REPO_NAME-$TASK"
BRANCH="feature/$TASK"
INCLUDE_FILE="$MAIN_ROOT/.worktreeinclude"

include_paths() {
  [ -f "$INCLUDE_FILE" ] || return 0
  local line
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%%#*}"
    line="$(printf '%s' "$line" | sed 's/[[:space:]]*$//; s/^[[:space:]]*//')"
    [ -n "$line" ] || continue
    case "$line" in
      /*|*..*) echo "スキップ（絶対pathや..は使えません）: $line" >&2; continue ;;
    esac
    printf '%s\n' "$line"
  done < "$INCLUDE_FILE"
}

# $TARGET/<rel>の親ディレクトリがすべて実ディレクトリならsuccessを返す。
# 途中にsymlinkがあると、書き込みや削除がworktreeの外へ届くため拒否する。
# createを渡すと、無い親ディレクトリを1段ずつ作る（mkdir -pはsymlinkをたどるので使わない）。
parents_inside_target() {
  local rel="$1" mode="${2:-}" dir="$TARGET" part
  local parent="${rel%/*}"
  local -a parts
  [ "$parent" != "$rel" ] && [ -n "$parent" ] || return 0
  # 未quoteのforで分割するとglobが展開されるため、readで分割する。
  IFS='/' read -r -a parts <<< "$parent"
  for part in "${parts[@]}"; do
    [ -n "$part" ] && [ "$part" != "." ] || continue
    dir="$dir/$part"
    if [ -L "$dir" ]; then
      return 1
    elif [ ! -e "$dir" ]; then
      # 無いディレクトリより下にsymlinkは存在しない。
      [ "$mode" = create ] || return 0
      mkdir -m 700 "$dir" || return 1
    elif [ ! -d "$dir" ]; then
      return 1
    fi
  done
}

copy_included() {
  local rel src dst
  while IFS= read -r rel; do
    src="$MAIN_ROOT/$rel"
    dst="$TARGET/$rel"
    if [ ! -f "$src" ] || [ -L "$src" ]; then
      echo "スキップ（通常ファイルがありません）: $rel"
      continue
    fi
    if ! parents_inside_target "$rel" || [ -e "$dst" ] || [ -L "$dst" ]; then
      echo "スキップ（コピー先の途中にsymlinkがあるか、すでにファイルがあります）: $rel" >&2
      continue
    fi
    if git -C "$TARGET" ls-files --error-unmatch -- "$rel" >/dev/null 2>&1 \
      || ! git -C "$TARGET" check-ignore -q --no-index -- "$rel"; then
      echo "スキップ（gitに無視されないpathです。.gitignoreへ追加してください）: $rel" >&2
      continue
    fi
    if ! parents_inside_target "$rel" create; then
      echo "スキップ（コピー先のディレクトリを作れません）: $rel" >&2
      continue
    fi
    (umask 077 && cp "$src" "$dst")
    chmod 600 "$dst"
    echo "コピー: ${rel}（権限600）"
  done < <(include_paths)
}

remove_included() {
  local rel
  while IFS= read -r rel; do
    if ! parents_inside_target "$rel"; then
      echo "スキップ（途中にsymlinkがあるため削除しません）: $rel" >&2
      continue
    fi
    if [ -f "$TARGET/$rel" ] && [ ! -L "$TARGET/$rel" ]; then
      rm -f -- "$TARGET/$rel"
      echo "削除: $rel"
    fi
  done < <(include_paths)
}

install_dependencies() {
  [ "$INSTALL" -eq 1 ] || return 0
  if [ -f "$TARGET/package-lock.json" ]; then
    (cd "$TARGET" && npm ci)
  elif [ -f "$TARGET/pnpm-lock.yaml" ]; then
    (cd "$TARGET" && pnpm install --frozen-lockfile)
  elif [ -f "$TARGET/yarn.lock" ]; then
    (cd "$TARGET" && yarn install --frozen-lockfile)
  else
    echo "lockfileがないため依存のinstallを省略しました。"
  fi
}

case "$ACTION" in
  add)
    if [ -e "$TARGET" ]; then
      echo "作成先がすでにあります: $TARGET" >&2
      exit 1
    fi
    git -C "$MAIN_ROOT" worktree add "$TARGET" -b "$BRANCH" ${BASE:+"$BASE"}
    copy_included
    install_dependencies
    echo "作成しました: ${TARGET}（${BRANCH}）"
    ;;
  remove)
    if [ ! -d "$TARGET" ]; then
      echo "worktreeがありません: $TARGET" >&2
      exit 1
    fi
    remove_included
    git -C "$MAIN_ROOT" worktree remove "$TARGET"
    git -C "$MAIN_ROOT" branch -d "$BRANCH"
    echo "削除しました: ${TARGET}（${BRANCH}）"
    ;;
  *)
    usage
    ;;
esac
