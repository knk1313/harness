#!/usr/bin/env bash
# AGENTS.md の Commands の表にある検査を動かし、結果を1検査1行で出す。
# 使い方: run.sh [--list] [リポジトリのパス]
# 終了コード: 全部通れば0、1つでも落ちれば1、動かした（--list では動かす）検査がないか、実行できないときは2。
set -u

die() { echo "$1" >&2; exit 2; }

list=""
repo=""
while [ $# -gt 0 ]; do
  case "$1" in
    --list) list=1 ;;
    -*) die "知らないオプション: $1" ;;
    *) [ -z "$repo" ] || die "リポジトリのパスは1つだけ渡す: $1"; repo=$1 ;;
  esac
  shift
done
repo=${repo:-.}
tpl="$(cd "$(dirname "$0")/../.." && pwd)/templates/setup/settings.json"
skiplist="$(cd "$(dirname "$0")" && pwd)/skip.json"
cd "$repo" >/dev/null 2>&1 || die "ディレクトリがない: $repo"
[ -f AGENTS.md ] || die "AGENTS.md がない: $repo"

read_rows() {
  LC_ALL=C awk '
  function trim(s) { sub(/^ +/, "", s); sub(/ +$/, "", s); return s }
  function emit(p, kind, c) { printf "%s\037%s\037%s\037%s\n", p, kind, c, dir }
  function cells(    n, i, s) {
    s = $0
    gsub(/\t/, " ", s)
    gsub(/\\\|/, "\002", s)
    sub(/^ *\|/, "", s)
    sub(/\| *$/, "", s)
    split("", f)
    n = split(s, f, "|")
    for (i = 1; i <= n; i++) { f[i] = trim(f[i]); gsub(/\002/, "|", f[i]) }
    return n
  }
  function columns(    n, i, h) {
    n = cells()
    for (i = 1; i <= n; i++) {
      h = tolower(f[i])
      if (!ccol && h ~ /^(commands?|コマンド)$/) ccol = i
      else if (!dcol && h ~ /^(directory|where|場所|実行する場所)$/) dcol = i
    }
    if (!ccol) { ccol = 2; dcol = 0 }
    for (pcol = 1; pcol == ccol || pcol == dcol; ) pcol++
  }
  function place(s) {
    if (!match(s, /[Rr]un [A-Za-z ]*in `[^`]+\/`/) && !match(s, /`[^`]+\/` *(の中)?で(、?すべて)?実行/)) return ""
    s = substr(s, RSTART, RLENGTH)
    sub(/^[^`]*`/, "", s)
    sub(/`.*$/, "", s)
    return s
  }
  function prose(s) { gsub(/`[^`]*`/, " ", s); return s }
  function is_check(p,    w, a, i, n) {
    w = tolower(p)
    gsub(/[^a-z0-9]+/, " ", w)
    if ((" " w " ") ~ / (deploy|deploys|deployment|publish|release|install) / || index(p, "デプロイ") || index(p, "公開") || index(p, "リリース")) return 0
    gsub(/雛型|ひな型/, "", p)
    if (index(p, "テスト") || index(p, "型") || index(p, "構文") || index(p, "検査") || index(p, "検証") || index(p, "読めるか") || index(p, "ビルド")) return 1
    n = split(w, a, " ")
    for (i = 1; i <= n; i++)
      if (a[i] ~ /^(test|tests|testing|unittest|unittests|lint|lints|linting|linter|type|types|typecheck|typechecks|typechecking|syntax|valid|validate|validates|validation|validity|check|checks|checking|build|builds|building)$/) return 1
    return 0
  }
  function spans(p, s,    n, rest, off, body, found, code) {
    while (match(s, /`+/)) {
      n = RLENGTH
      rest = substr(s, RSTART + n)
      off = 0
      body = ""
      found = 0
      while (match(substr(rest, off + 1), /`+/)) {
        if (RLENGTH == n) { body = substr(rest, 1, off + RSTART - 1); s = substr(rest, off + RSTART + n); found = 1; break }
        off += RSTART + RLENGTH - 1
      }
      if (!found) break
      body = trim(body)
      emit(p, "cmd", body)
      code++
    }
    return code
  }
  { sub(/\r$/, "") }
  /^ *(```|~~~)/ { if (rowno) exit; fence = !fence; next }
  fence { next }
  /^##?[ \t]/ {
    if (section) exit
    if ($0 ~ /^##[ \t]+(Commands|コマンド)[ \t]*$/) section = 1
    next
  }
  !section { next }
  !/^ *\|/ { if (rowno) exit; if (!base) base = place($0); next }
  {
    rowno++
    if (rowno == 1) { columns(); next }
    if ($0 ~ /^[ |:-]*$/) next
    cells()
    p = f[pcol]
    cell = f[ccol]
    dir = ""
    if (dcol) { if (match(f[dcol], /^`[^`]+`/)) dir = trim(substr(f[dcol], 2, RLENGTH - 2)) }
    else if (tolower(p) !~ / root/ && !index(p, "ルート")) dir = base
    what = prose(p)
    if (ccol < pcol) what = what " " cell
    if (!is_check(what)) next
    if (substr(cell, 1, 1) != "`" || !spans(p, cell)) emit(p, "text", cell)
  }
  END { if (rowno) emit("", "table", "") }
' AGENTS.md
}

rows=$(read_rows) || die "AGENTS.md を読めない: $repo/AGENTS.md"
[ -n "$rows" ] || die "AGENTS.md の Commands（コマンド）の節に表がない: $repo/AGENTS.md"

settings=("$tpl" "$skiplist")
for f in .claude/settings.json .claude/settings.local.json "${HOME:-}/.claude/settings.json"; do
  [ -f "$f" ] && settings[${#settings[@]}]=$f
done
rules='[]'
for f in "${settings[@]}"; do
  rules=$(jq -ce --argjson acc "$rules" '
    if type == "object" and ((.permissions // {}) | type == "object")
      and ([(.permissions // {}) | .deny, .ask | . // [] | type == "array" and all(type == "string")] | all)
    then $acc + (.permissions.deny // []) + (.permissions.ask // [])
    else error("shape") end' "$f" 2>/dev/null) || die "権限の設定を読めないので、何も動かさない: $f"
done

blocking_rule() {
  jq -rn --arg c "$1" --argjson rules "$rules" '
    def squash: gsub("[ \t]+"; " ") | sub("^ "; "") | sub(" $"; "");
    def literal: split("*") | map(gsub("(?<c>[\\\\.^$|?+()\\[\\]{}])"; "\\\(.c)")) | join(".*");
    def regex:
      sub(":\\*$"; " *")
      | if endswith(" *") then "^" + (.[:-2] | literal) + "( .*)?$" else "^" + literal + "$" end;
    def bare: sub("^(\\(|\\{| |! |(do|then|else|elif|if|while|until) |[A-Za-z_][A-Za-z0-9_]*=(\"[^\"]*\"|\u0027[^\u0027]*\u0027|[^ \"\u0027]*) )+"; "") | sub("[ )}]+$"; "");
    def wrapped:
      if test("^(timeout|gtimeout|nohup|nice|ionice|stdbuf|time|command|exec|builtin|caffeinate|xargs|parallel)( |$)")
      then split(" ") as $w | range(1; $w | length) | $w[.:] | join(" ") else empty end;
    [$c | gsub("[0-9]*>&[0-9-]+"; "") | gsub("&&|\\|\\||[;|&()`\n]"; "\n") | split("\n")[] | squash | select(. != "") | ., (bare | ., wrapped)] as $parts
    | first($rules[]
        | . as $rule
        | select($rule == "Bash" or (($rule | startswith("Bash(") and endswith(")"))
            and (($rule[5:-1] | regex) as $re | any($parts[]; test($re)))))) // ""'
}

placeholder() {
  local re='<([^ <>|&;]|[^ <>|&;][^<>|&;]*[^ <>|&;])>([ /.]|$)'
  [[ "$1" =~ $re ]] && printf '<%s>' "${BASH_REMATCH[1]}"
}

missing() {
  local cmd=$1 ops='[;&|<>()]*' first pm i name
  local -a w
  read -r -a w <<<"$cmd"
  first=${w[0]:-}
  case "$first" in
    [A-Za-z_]*=* | \$* | \"* | \'* | \~* | \(* | \!* | \{*) return 0 ;;
  esac
  first=${first%%$ops}
  [ -n "$first" ] || return 0
  if ! bash -c 'command -v -- "$1" >/dev/null 2>&1' _ "$first"; then
    case "$first" in */*) [ ! -e "$first" ] || { echo "not a command: $first"; return 0; } ;; esac
    echo "not found: $first"
    return 0
  fi
  case "$cmd " in *" --watch "*) echo "does not end: --watch"; return 0 ;; esac
  case "$first" in npm | pnpm | yarn) pm=$first ;; *) return 0 ;; esac
  case "${cmd%% -- *} " in *" -w "* | *" --workspace"* | *" --prefix"* | *" --if-present "*) return 0 ;; esac
  i=1
  while :; do case "${w[i]:-}" in -s | --silent) i=$((i + 1)) ;; *) break ;; esac; done
  name=${w[i]:-}
  name=${name%%$ops}
  case "$name" in
    run | run-script)
      i=$((i + 1))
      while :; do case "${w[i]:-}" in -s | --silent) i=$((i + 1)) ;; *) break ;; esac; done
      name=${w[i]:-}
      name=${name%%$ops}
      ;;
    test) ;;
    t) [ "$pm" = yarn ] || name=test ;;
    start) ;;
    add | audit | bin | cache | config | constraints | create | dedupe | deploy | dlx | doctor | env | exec | explain | fetch | global | help | i | import | info | init | install | licenses | link | list | ls | m | multi | node | npm | outdated | pack | patch | plugin | prune | publish | rebuild | recursive | remove | root | search | server | set | setup | stage | store | unlink | up | update | upgrade | version | versions | why | workspace | workspaces) return 0 ;;
    *) [ "$pm" = npm ] && return 0 ;;
  esac
  case "$name" in "" | -*) return 0 ;; esac
  case "$name" in dev | start | serve | preview | watch | *:dev | *:watch | dev:* | watch:*) echo "does not end: $name"; return 0 ;; esac
  [ "$pm" != npm ] && [ -e "node_modules/.bin/$name" ] && return 0
  if [ -f package.json ]; then
    jq -e . package.json >/dev/null 2>&1 || return 0
    jq -e --arg n "$name" '.scripts[$n]? != null' package.json >/dev/null 2>&1 && return 0
  fi
  echo "no script: $name"
}

log=""
if [ -z "$list" ]; then
  log=$(mktemp "${TMPDIR:-/tmp}/harness-check.XXXXXX") || die "一時ファイルを作れない"
  trap 'rm -f "$log"' EXIT
fi

passed=0
failed=0
skipped=0
torun=0
skip() { skipped=$((skipped + 1)); printf 'skip\t%s\t%s\t(%s)\n' "$1" "$2" "$3"; }

while IFS=$'\037' read -r purpose kind cmd dir; do
  case "$kind" in
    table) continue ;;
    text) skip "$purpose" "$cmd" "not a command"; continue ;;
  esac
  shown=$cmd
  [ -z "$dir" ] || shown="cd $dir && $cmd"
  value=$(placeholder "$cmd")
  if [ -n "$dir" ] && [ ! -d "$dir" ]; then why="no directory: $dir"
  elif [ -n "$value" ]; then why="needs a value: $value"
  else why=$(CDPATH="" cd -- "${dir:-.}" && missing "$cmd"); fi
  if [ -z "$why" ]; then
    rule=$(blocking_rule "$cmd") || die "権限のルールと照らせないので、ここで止める: $cmd"
    [ -z "$rule" ] || why="needs approval: $rule"
  fi
  if [ -n "$why" ]; then skip "$purpose" "$shown" "$why"; continue; fi
  if [ -n "$list" ]; then
    torun=$((torun + 1))
    printf 'run\t%s\t%s\n' "$purpose" "$shown"
    continue
  fi
  (CDPATH="" cd -- "${dir:-.}" && exec bash -e -o pipefail -c "$cmd") >"$log" 2>&1 </dev/null
  code=$?
  if [ "$code" = 0 ]; then
    passed=$((passed + 1))
    printf 'ok\t%s\t%s\n' "$purpose" "$shown"
  else
    failed=$((failed + 1))
    printf 'FAIL\t%s\t%s\t(exit %s)\n' "$purpose" "$shown" "$code"
    tail -n 40 "$log" | LC_ALL=C awk '{ print "    " $0 }'
  fi
done <<<"$rows"

[ $((passed + failed + torun + skipped)) -gt 0 ] || echo "検査の行がない: $repo/AGENTS.md"
if [ -n "$list" ]; then
  printf '%s to run, %s skipped\n' "$torun" "$skipped"
  [ "$torun" -gt 0 ] || exit 2
  exit 0
fi
printf '%s passed, %s failed, %s skipped\n' "$passed" "$failed" "$skipped"
[ "$failed" = 0 ] || exit 1
[ "$passed" -gt 0 ] || exit 2
exit 0
