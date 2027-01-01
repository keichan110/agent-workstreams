#!/bin/sh
# Claude Code のフックから呼ばれ、子セッションが動いているか、止まったかを記録する。
# status.md を書いたセッションを、その機能の担当とみなす。記録先は <機能フォルダ>/.session(セッションID、様子、時刻)。
root="$HOME/.workstreams"
[ -d "$root" ] || exit 0
input=$(cat)
field() { printf '%s' "$input" | grep -o "\"$1\": *\"[^\"]*\"" | head -n 1 | sed 's/^"[^"]*": *"//; s/"$//'; }

sid=$(field session_id)
[ -n "$sid" ] || exit 0
case $(field hook_event_name) in
  Notification) signal=許可待ち ;;
  Stop) signal=応答終了 ;;
  StopFailure) signal=エラー ;;
  SessionEnd) signal=終了 ;;
  *) signal=動作中 ;;
esac
# バックグラウンドの処理を待つ間は、応答が終わっても止まっていない
[ "$signal" = 応答終了 ] && printf '%s' "$input" | grep -q '"background_tasks": *\[ *{' && signal=動作中
now=$(date +%s)
changed=

# status.md を書いたら、この機能の担当として登録する
case $(field tool_name) in
  Write | Edit)
    path=$(field file_path | tr '\\' '/' | tr -s '/')
    case $path in
      */.workstreams/*/*/status.md)
        dir="$root/${path##*/.workstreams/}"
        dir=${dir%/status.md}
        [ "$(head -n 1 "$dir/.session" 2>/dev/null)" = "$sid" ] || { printf '%s\n%s\n%s\n' "$sid" "$signal" "$now" > "$dir/.session"; changed=1; }
        ;;
    esac
    ;;
esac

# 担当する機能の様子を書く。同じ様子が続く間は、1分に1回まで
for f in "$root"/*/*/.session; do
  [ -f "$f" ] || continue
  { read -r id; read -r last; read -r at; } < "$f"
  [ "$id" = "$sid" ] || continue
  [ "$last" = "$signal" ] && [ $((now - at)) -lt 60 ] && continue
  printf '%s\n%s\n%s\n' "$sid" "$signal" "$now" > "$f"
  changed=1
done

case $input in *.workstreams*) changed=1 ;; esac
[ -z "$changed" ] || sh "$(dirname "$0")/../dashboard/update.sh"
exit 0
