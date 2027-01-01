#!/bin/sh
# ~/.workstreams の状況ファイルと判断メモを読み、ダッシュボードの表示データを作り直す。
# 使うのは sh、awk、sed、date だけ。表示は ~/.workstreams/dashboard.html をブラウザで開く。
LC_ALL=C
export LC_ALL
here=$(cd "$(dirname "$0")" && pwd)
root="$HOME/.workstreams"
mkdir -p "$root/_shared" && cd "$root" || exit 1
cmp -s "$here/dashboard.html" dashboard.html || cp "$here/dashboard.html" dashboard.html

tmp="_shared/data.js.$$"
trap 'rm -f "$tmp" "$tmp.at"' EXIT

# 作っている間に元のファイルが変わったら作り直す(同時に動いた古い結果を残さないため)
while
: > "$tmp.at"

# 1行目の印で種類を分けて流し、最後の awk がまとめる
for dir in */*/; do
  dir=${dir%/}
  case $dir in _shared/* | '*/*') continue ;; esac
  [ -f "$dir/status.md" ] || [ -d "$dir/decisions" ] || continue
  printf 'F%s\n' "$dir"
  if [ -f "$dir/status.md" ]; then
    printf 'T%s\n' "$(date -r "$dir/status.md" +%s)"
    sed 's/^/S/' "$dir/status.md"
    echo
  fi
  [ -f "$dir/.session" ] && sed 's/^/A/' "$dir/.session"
  for f in "$dir"/decisions/*.html; do
    [ -f "$f" ] || continue
    printf 'M%s\nU%s\n' "${f##*/}" "$(date -r "$f" +%s)"
    sed 's/^/H/' "$f"
    echo
  done
  for f in "$dir"/screenshots/*; do
    case $f in *.png | *.jpg | *.jpeg | *.gif | *.webp) printf 'P%s\n' "${f##*/}" ;; esac
  done
done | awk -v now="$(date +%s)" '
function q(s) { gsub(/\\/, "\\u005c", s); gsub(/"/, "\\u0022", s); gsub(/[\001-\037]/, " ", s); return "\"" s "\"" }
function text(s) { gsub(/<[^>]*>/, "", s); gsub(/&lt;/, "<", s); gsub(/&gt;/, ">", s); gsub(/&quot;/, "\"", s); gsub(/&amp;/, "\\&", s); gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
function attr(s, name) { return match(s, name "=\"[^\"]*\"") ? substr(s, RSTART + length(name) + 2, RLENGTH - length(name) - 3) : "" }
function endmemo() {
  if (memo == "") return
  memos = memos (memos == "" ? "" : ",") "\n  {\"file\":" q(memo) ",\"time\":" mtime + 0 ",\"status\":" q(mstatus) ",\"tags\":" q(mtags) ",\"title\":" q(text(h1)) "}"
  memo = ""
}
function endfeature() {
  endmemo()
  if (dir == "") return
  printf "%s\n {\"dir\":%s,\"time\":%d,\"title\":%s,\"state\":%s,\"phase\":%s,\"worktree\":%s,\"body\":%s,\"signal\":%s,\"signalTime\":%d,\"shots\":[%s],\"memos\":[%s]}", (n++ ? "," : ""), q(dir), stime, q(fm["title"]), q(fm["state"]), q(fm["phase"]), q(fm["worktree"]), q(body), q(act[2]), act[3], shots, memos
}
BEGIN { printf "WS({\"time\":%d,\"features\":[", now }
{ sub(/\r$/, ""); kind = substr($0, 1, 1); s = substr($0, 2) }
kind == "F" { endfeature(); dir = s; stime = 0; body = shots = memos = ""; line = front = na = 0; split("", fm); split("", act) }
kind == "T" { stime = s }
kind == "S" {
  line++
  if (s == "---" && (line == 1 || front)) { front = (line == 1); next }
  if (front) { i = index(s, ":"); k = substr(s, 1, i - 1); v = substr(s, i + 1); gsub(/^[ \t"]+|[ \t"]+$/, "", v); fm[k] = v }
  else if (s != "") body = body (body == "" ? "" : " / ") s
}
kind == "A" { act[++na] = s }
kind == "M" { endmemo(); memo = s; mstatus = mtags = h1 = ""; inh1 = 0 }
kind == "U" { mtime = s }
kind == "H" {
  if (mstatus == "") mstatus = attr(s, "data-status")
  if (mtags == "") mtags = attr(s, "data-tags")
  if (h1 == "" && s ~ /<h1[ >]/) inh1 = 1
  if (inh1) { h1 = h1 s " "; if (s ~ /<\/h1>/) { sub(/<\/h1>.*/, "", h1); inh1 = 0 } }
}
kind == "P" { shots = shots (shots == "" ? "" : ",") q(s) }
END { endfeature(); print "\n]})" }
' > "$tmp" && mv -f "$tmp" _shared/data.js
[ -n "$(find . -path ./_shared -prune -o -type f -newer "$tmp.at" -print)" ]
do :; done
