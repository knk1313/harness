#!/usr/bin/env bash
set -uf
cmd=$(jq -r '.tool_input.command // empty' 2>/dev/null) || exit 0
[ -n "$cmd" ] || exit 0

flat=$(printf '%s\n' "$cmd" | awk '
  function push(k) { sp++; ctx[sp] = k; dep[sp] = 0; sub_[sp] = 0; qline[sp] = NR; qpos[sp] = i }
  function wordstart(j,   p) { if (j == 1) return 1; p = substr(line, j - 1, 1); return p ~ /[ \t;&|()`]/ }
  function closequote(   raw) {
    raw = (qline[sp] == NR) ? substr(line, qpos[sp] + 1, i - qpos[sp] - 1) : ""
    sp--
    buf = buf ((raw ~ /^\/dev\/[A-Za-z0-9_.\/-]*$/) ? raw : "Q")
  }
  BEGIN { sp = 1; ctx[1] = "n"; dep[1] = 0; skip = ""; out = "" }
  {
    line = $0
    if (skip != "") {
      t = line
      if (strip) sub(/^\t+/, "", t)
      if (t == skip) skip = ""
      next
    }
    pend = ""; pstrip = 0; buf = ""
    n = length(line); i = 1
    while (i <= n) {
      c = substr(line, i, 1); k = ctx[sp]
      if (k == "s") { if (c == "\047") closequote(); i++; continue }
      if (k == "a") {
        if (substr(line, i, 2) == "))" && dep[sp] == 0) { sp--; i += 2; continue }
        if (c == "(") dep[sp]++
        else if (c == ")" && dep[sp] > 0) dep[sp]--
        i++; continue
      }
      if (k == "b") { if (substr(line, i, 2) == "]]") { sp--; i += 2; continue } i++; continue }
      if (k == "d") {
        if (c == "\\") { i += 2; continue }
        if (substr(line, i, 3) == "$((") { push("a"); i += 3; continue }
        if (substr(line, i, 2) == "$(") { push("n"); sub_[sp] = 1; i += 2; buf = buf " "; continue }
        if (c == "\"") closequote()
        i++; continue
      }
      if (c == "#" && wordstart(i)) break
      if (c == "\\") { i += 2; buf = buf " "; continue }
      if (c == "\047") { push("s"); i++; continue }
      if (c == "\"") { push("d"); i++; continue }
      if (substr(line, i, 3) == "$((") { push("a"); i += 3; buf = buf " "; continue }
      if (substr(line, i, 2) == "((" && wordstart(i)) { push("a"); i += 2; buf = buf " "; continue }
      if (substr(line, i, 2) == "[[" && wordstart(i)) { push("b"); i += 2; buf = buf " "; continue }
      if (substr(line, i, 2) == "$(") { push("n"); sub_[sp] = 1; i += 2; buf = buf " "; continue }
      if (c == "(") { dep[sp]++; buf = buf c; i++; continue }
      if (c == ")") {
        if (dep[sp] > 0) { dep[sp]--; buf = buf c }
        else if (sp > 1 && sub_[sp]) { sub_[sp] = 0; sp--; buf = buf " " }
        else buf = buf c
        i++; continue
      }
      if (substr(line, i, 3) == "<<<") { buf = buf " "; i += 3; continue }
      if (substr(line, i, 2) == "<<") {
        i += 2; pstrip = 0
        if (substr(line, i, 1) == "-") { pstrip = 1; i++ }
        while (substr(line, i, 1) == " " || substr(line, i, 1) == "\t") i++
        rest = substr(line, i)
        if (match(rest, /^(\\|["\047])?[A-Za-z_][A-Za-z0-9_]*["\047]?/)) {
          w = substr(rest, 1, RLENGTH); i += RLENGTH
          gsub(/["\047\\]/, "", w); pend = w
        }
        buf = buf " "; continue
      }
      buf = buf c; i++
    }
    out = out buf "\n"
    if (pend != "") { skip = pend; strip = pstrip }
  }
  END { printf "%s", out }
')

found=""
add() { found="${found:+$found, }$1"; }
cmdpos='(^|[;&|(`])[[:space:]]*'

while IFS= read -r m; do
  target=$(printf '%s' "$m" | sed -E 's/^[0-9&]*>>?\|?[[:space:]]*//')
  case "$target" in
    ""|/dev/*) ;;
    *) add "リダイレクト ${m}" ;;
  esac
done < <(printf '%s' "$flat" | grep -oE '[0-9&]*>>?\|?[[:space:]]*[^[:space:];&|()<>]*')

while IFS= read -r m; do
  for w in ${m#*tee}; do
    case "$w" in
      -*|/dev/*) ;;
      *) add "tee ${w}"; break ;;
    esac
  done
done < <(printf '%s' "$flat" | grep -oE "${cmdpos}tee([[:space:]]+[^[:space:];&|()<>]+)*")

printf '%s' "$flat" | grep -qE "${cmdpos}sed[[:space:]]([^;&|]*[[:space:]])?(-[nEeflrsuz]*i([[:space:].Q]|\$)|--in-place)" && add "sed -i"
printf '%s' "$flat" | grep -qE "${cmdpos}perl[[:space:]]([^;&|]*[[:space:]])?-[0aceEFlnpsTtuUWwX]*i([[:space:].Q]|[A-Za-z]*([[:space:]]|\$)|\$)" && add "perl -i"

[ -z "$found" ] && exit 0
echo "シェルでファイルを書かない。作成は Write、変更は Edit ツールで行う（見つけた形: ${found}）。出力を捨てるだけなら /dev/null に向ける。" >&2
exit 2
