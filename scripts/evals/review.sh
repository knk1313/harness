#!/usr/bin/env bash
set -u -o pipefail

die() { echo "$1" >&2; exit 2; }
usage="使い方:
  review.sh run [--runs N] [--model 名前] [--case 名前] [--budget 1回の上限（ドル）] <結果のフォルダ>
  review.sh prepare <ケース> <空のフォルダ>
  review.sh grade <結果のフォルダ>
  review.sh list"
root="$(cd "$(dirname "$0")/../.." && pwd)"
cases="$root/evals/diff-review"
work=""
misses_plain=0
misses_skill=0

names() { (cd "$cases" && ls -d */ | sed 's#/$##'); }

prepare() {
  local from="$cases/$1" to=$2
  [ -n "$1" ] && [ -f "$from/expect.json" ] || die "ケースがない: $1"
  mkdir -p "$to" && [ -z "$(ls -A "$to")" ] || die "空のフォルダではない: $to"
  cp -R "$from/before/." "$to/" || die "写せない: $to"
  (
    cd "$to" || exit 1
    export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
    git init -q . && git symbolic-ref HEAD refs/heads/main && git add -A &&
      git -c user.name=eval -c user.email=eval@example.com commit -qm "feat: 最初の版" && git checkout -q -b change
  ) || die "リポジトリを作れない: $to"
  cp -R "$from/after/." "$to/"
}

grade() {
  [ -d "$1" ] || die "ディレクトリがない: $1"
  local f base arm rest name
  for f in "$1"/*.json "$1"/*.failed; do
    [ -f "$f" ] || continue
    base=$(basename "$f"); base=${base%.*}
    arm=${base%%.*}; rest=${base#*.}; name=${rest%.*}
    [ -f "$cases/$name/expect.json" ] || { echo "ケースがない結果を飛ばした: $base" >&2; continue; }
    jq -r --arg arm "$arm" --arg name "$name" --slurpfile e "$cases/$name/expect.json" '
      def path: tostring | sub("^\\./"; "") | sub("^[ab]/"; "");
      def hits($b): (.file | path) as $f | .line as $l | any(($b, ($b.also // [])[]); .file == $f and $l >= .from - 2 and $l <= .to + 2);
      $e[0].bugs as $bugs
      | if (.findings | type) != "array" then [$arm, $name, 0, ($bugs | length), 0, (.cost // 0), 1]
        else [.findings[] | select(.must_fix == true and (.line | type) == "number")] as $f
          | [$arm, $name,
             ([$bugs[] | . as $b | select(any($f[]; hits($b)))] | length),
             ($bugs | length),
             ([$f[] | . as $x | select(any($bugs[]; . as $b | $x | hits($b)) | not)] | length),
             (.cost // 0), 0]
        end | map(tostring) | join("\t")' "$f" 2>/dev/null \
      || printf '%s\t%s\t0\t%s\t0\t0\t1\n' "$arm" "$name" "$(jq '.bugs | length' "$cases/$name/expect.json")"
  done | LC_ALL=C awk '
    BEGIN { FS = "\t" }
    {
      if (!($1 in runs)) order[++arms] = $1
      runs[$1]++; found[$1] += $3; planted[$1] += $4; extra[$1] += $5; cost[$1] += $6; broken[$1] += $7
      k = $1 SUBSEP $2
      if (!($2 in known)) { known[$2] = 1; list[++total] = $2 }
      cf[k] += $3; cp[k] += $4; ce[k] += $5; seen[k] = 1
    }
    END {
      if (!arms) exit 3
      print "| 方法 | 回数 | 見つけたバグ | 余計な指摘 | 費用（ドル） | 結果なし |"
      print "| --- | --- | --- | --- | --- | --- |"
      for (i = 1; i <= arms; i++) { a = order[i]; printf "| %s | %d | %d / %d | %d | %.2f | %d |\n", a, runs[a], found[a], planted[a], extra[a], cost[a], broken[a] }
      print ""
      line = "| ケース |"; rule = "| --- |"
      for (i = 1; i <= arms; i++) { line = line " " order[i] " |"; rule = rule " --- |" }
      print line; print rule
      for (j = 1; j <= total; j++) {
        line = "| " list[j] " |"
        for (i = 1; i <= arms; i++) { k = order[i] SUBSEP list[j]; line = line ((k in seen) ? sprintf(" %d / %d、余計 %d |", cf[k], cp[k], ce[k]) : " - |") }
        print line
      }
    }' || die "採点できる結果がない: $1"
}

schema='{"type":"object","required":["findings"],"properties":{"findings":{"type":"array","items":{"type":"object","required":["file","line","must_fix","what"],"properties":{"file":{"type":"string","description":"リポジトリの一番上からのパス"},"line":{"type":"integer","description":"変更後のファイルの行"},"must_fix":{"type":"boolean","description":"このまま入れてはいけないなら true。好み、提案、参考なら false"},"what":{"type":"string"}}}}}}'
plain="mainからの差分（コミットしていない変更も含む）をレビューして。ファイルは変えないで。"
skill="diff-review スキルを使って、${plain}"

run() {
  local spent runs=1 model=sonnet only="" budget=2 out="" turn=0 name arm i here answer prompt about part count
  while [ $# -gt 0 ]; do
    case "$1" in
      --runs | --model | --case | --budget)
        [ $# -ge 2 ] || die "$usage"
        case "$1" in --runs) runs=$2 ;; --model) model=$2 ;; --case) only=$2 ;; --budget) budget=$2 ;; esac
        shift 2 ;;
      -*) die "知らないオプション: $1" ;;
      *) [ -z "$out" ] || die "$usage"; out=$1; shift ;;
    esac
  done
  [ -n "$out" ] || die "$usage"
  case "$runs" in "" | *[!0-9]* | 0*) die "--runs は1以上の整数: $runs" ;; esac
  [ -z "$only" ] || [ -f "$cases/$only/expect.json" ] || die "ケースがない: $only"
  command -v claude >/dev/null 2>&1 || die "claude がない"
  mkdir -p "$out" || die "作れない: $out"
  work=$(mktemp -d "${TMPDIR:-/tmp}/harness-eval.XXXXXX") || die "一時フォルダを作れない"
  work=$(cd "$work" && pwd -P) || die "一時フォルダに入れない"
  trap 'rm -rf "${work:?}"' EXIT
  mkdir -p "$work/plugin/scripts"
  for part in .claude-plugin skills agents commands hooks scripts/review scripts/hooks; do
    cp -R "$root/$part" "$work/plugin/$part" || die "写せない: $part"
  done
  jq '{permissions: {deny: .permissions.deny}}' "$root/templates/setup/settings.json" > "$work/settings.json" || die "禁止のルールを写せない"
  about="model=$model budget=$budget prompt=$(printf '%s\n' "$plain" "$skill" "$schema" | cksum) files=$(cd "$root" && find .claude-plugin skills agents commands hooks scripts/review scripts/hooks evals/diff-review -type f | LC_ALL=C sort | while IFS= read -r part; do printf '%s\n' "$part"; cat "$part"; done | cksum)"
  if [ -f "$out/.about" ]; then
    [ "$(cat "$out/.about")" = "$about" ] || die "モデル、費用の上限、頼む文、スキル、ケースのどれかが、この結果のときと違う。別のフォルダを使う: $out"
  else
    [ -z "$(ls "$out"/*.json "$out"/*.failed 2>/dev/null)" ] || die "何で測ったか分からない結果がある。別のフォルダを使う: $out"
    printf '%s\n' "$about" > "$out/.about"
  fi
  for name in ${only:-$(names)}; do
    i=0
    while [ "$i" -lt "$runs" ]; do
      i=$((i + 1))
      for arm in plain skill; do
        answer="$out/$arm.$name.$i.json"
        if [ -s "$answer" ]; then echo "済み: $arm $name $i" >&2; continue; fi
        turn=$((turn + 1))
        here="$work/$turn"
        mkdir -p "$here/tmp"
        prepare "$name" "$here/repo"
        prompt=$plain
        set -- --setting-sources project --settings "$work/settings.json"
        if [ "$arm" = skill ]; then prompt=$skill; set -- "$@" --plugin-dir "$work/plugin"; fi
        (cd "$here/repo" && TMPDIR="$here/tmp" claude -p "$prompt" "$@" --model "$model" --max-budget-usd "$budget" \
          --no-session-persistence --output-format json --json-schema "$schema" --add-dir "$here/tmp" \
          --permission-mode acceptEdits \
          --allowedTools Read Grep Glob Agent Skill "Bash(bash $work/plugin/scripts/review/diff.sh *)" "Bash(bash \"$work/plugin/scripts/review/diff.sh\" *)" "Bash(bash $work/plugin/scripts/review/coverage.sh *)" "Bash(bash \"$work/plugin/scripts/review/coverage.sh\" *)" "Bash(git diff *)" "Bash(git log *)" "Bash(git status *)" "Bash(git show *)" \
          </dev/null) > "$here/raw"
        spent=$(jq -r '.cost // 0' "${answer%.json}.failed" 2>/dev/null || echo 0)
        if jq -e '.structured_output.findings | type == "array"' "$here/raw" >/dev/null 2>&1; then
          jq --argjson before "${spent:-0}" '{findings: .structured_output.findings, cost: ($before + (.total_cost_usd // 0))}' "$here/raw" > "$answer"
          rm -f "${answer%.json}.failed"
          eval "misses_$arm=0"
          echo "終わり: $arm $name $i" >&2
        else
          echo "結果なし: $arm $name $i: $(jq -r '.result // .subtype // empty' "$here/raw" 2>/dev/null | head -n 1 | cut -c 1-200)" >&2
          jq -n --argjson before "${spent:-0}" --slurpfile raw "$here/raw" '{cost: ($before + ($raw[0].total_cost_usd? // 0))}' > "${answer%.json}.failed" 2>/dev/null \
            || printf '{"cost":%s}\n' "${spent:-0}" > "${answer%.json}.failed"
          eval "misses_$arm=\$((misses_$arm + 1)); count=\$misses_$arm"
          [ "$count" -lt 3 ] || die "$arm で3回続けて結果が取れないので止める"
        fi
      done
    done
  done
  grade "$out"
  [ -z "$(ls "$out"/*.failed 2>/dev/null)" ] || { echo "結果が取れなかった回がある。同じコマンドで、その分だけやり直せる" >&2; return 1; }
}

case "${1:-}" in
  run) shift; run "$@" ;;
  prepare) [ $# = 3 ] || die "$usage"; prepare "$2" "$3" ;;
  grade) [ $# = 2 ] || die "$usage"; grade "$2" ;;
  list) names ;;
  -h | --help) echo "$usage" ;;
  *) die "$usage" ;;
esac
