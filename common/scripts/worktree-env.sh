#!/bin/sh
# worktree ごとに重ならないポートと DB 名を割り当て、.env.worktree に書く。
#
#   worktree-env.sh [フォルダ]   手動用。.worktreeinclude のファイルで足りないものも、メインからコピーする
#   worktree-env.sh --hook       Claude Code の SessionStart / CwdChanged フック用。stdin の JSON の cwd を使う
#
# 割り当てる値は、リポジトリ直下の worktree.env.template に NAME=value で書く。
#   {{port 3000}}  3000 + 10 × この worktree の番号(1から)
#   {{id}}         この worktree だけの名前(英小文字、数字、_ だけ。45字以内)
# メインのチェックアウトと、worktree.env.template がないリポジトリでは、値を割り当てない。
set -eu

hook=
if [ "${1:-}" = --hook ]; then
  hook=1
  # Windows のパスは JSON では \\ 区切りなので / に直す
  dir=$(sed -n 's/.*"cwd" *: *"\([^"]*\)".*/\1/p' | head -n 1 | sed 's/\\\\/\//g')
else
  dir=${1:-.}
fi

cd "${dir:-.}"
root=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
cd "$root"
gitdir=$(cd "$(git rev-parse --git-dir)" && pwd -P)
common=$(cd "$(git rev-parse --git-common-dir)" && pwd -P)
[ "$gitdir" != "$common" ] || exit 0

if [ -z "$hook" ] && [ -f .worktreeinclude ]; then
  main=$(git worktree list --porcelain | sed -n '1s/^worktree //p')
  git -C "$main" ls-files --others --ignored --exclude-from="$root/.worktreeinclude" |
    git -C "$main" -c core.quotePath=false check-ignore --stdin |
    while IFS= read -r f; do
      [ -e "$f" ] && continue
      mkdir -p "$(dirname "$f")" && cp -p "$main/$f" "$f" && echo "コピーしました: $f"
    done
fi

[ -f worktree.env.template ] || exit 0

# 番号は worktree の git 管理フォルダに置く。worktree を消すと、git が一緒に消す
slot_file=$gitdir/worktree-env-slot
if [ ! -s "$slot_file" ]; then
  lock=$common/worktree-env.lock
  tries=0
  until mkdir "$lock" 2>/dev/null; do
    tries=$((tries + 1))
    # 途中で落ちた処理のロックが残っている
    [ "$tries" -lt 10 ] || { rmdir "$lock" 2>/dev/null || true; tries=0; }
    sleep 1
  done
  trap 'rmdir "$lock" 2>/dev/null || true' EXIT
  if [ ! -s "$slot_file" ]; then
    slot=1
    while cat "$common"/worktrees/*/worktree-env-slot 2>/dev/null | grep -qx "$slot"; do
      slot=$((slot + 1))
    done
    echo "$slot" > "$slot_file"
  fi
fi
slot=$(cat "$slot_file")

name=$(basename "$root" | tr '[:upper:]' '[:lower:]' | LC_ALL=C tr -c 'a-z0-9\n' '_' | cut -c 1-30)
id=${name}_$(printf '%s' "$root" | cksum | cut -d ' ' -f 1)

tmp=.env.worktree.$$
awk -v slot="$slot" -v id="$id" '
  function bad(why) { print "worktree.env.template " NR "行目: " why > "/dev/stderr"; failed = 1 }
  { sub(/\r$/, "") }
  /^[ \t]*(#|$)/ { next }
  !/^[A-Za-z_][A-Za-z0-9_]*=/ { bad("NAME=value の形ではありません"); next }
  /["\047]/ { bad("引用符は使えません"); next }
  {
    i = index($0, "="); v = substr($0, i + 1)
    while (match(v, /[{][{]port [0-9]+[}][}]/))
      v = substr(v, 1, RSTART - 1) (substr(v, RSTART + 7, RLENGTH - 9) + slot * 10) substr(v, RSTART + RLENGTH)
    gsub(/[{][{]id[}][}]/, id, v)
    if (v ~ /[{][{]/) { bad("使えるのは {{port 番号}} と {{id}} だけです"); next }
    print substr($0, 1, i) "\047" v "\047"
  }
  END { exit failed }
' worktree.env.template > "$tmp" || { rm -f "$tmp"; exit 1; }
mv "$tmp" .env.worktree

if [ -n "$hook" ] && [ -n "${CLAUDE_ENV_FILE:-}" ]; then
  sed 's/^/export /' .env.worktree >> "$CLAUDE_ENV_FILE"
fi
echo "この worktree に割り当てた値(.env.worktree):"
cat .env.worktree
git check-ignore -q .env.worktree || echo "注意: .env.worktree を .gitignore に足してください。"
