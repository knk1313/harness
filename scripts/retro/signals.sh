#!/usr/bin/env bash
set -u -o pipefail

die() { echo "$1" >&2; exit 2; }
usage="使い方: signals.sh [--days N | --previous] [記録のファイル（*.jsonl）]"

days=""
previous=""
file=""
while [ $# -gt 0 ]; do
  case "$1" in
    --days) [ $# -ge 2 ] || die "$usage"; days=$2; shift 2 ;;
    --previous) previous=1; shift ;;
    -h | --help) echo "$usage"; exit 0 ;;
    -*) die "知らないオプション: $1（${usage}）" ;;
    *) [ -z "$file" ] || die "$usage"; file=$1; shift ;;
  esac
done
[ $(( (${#days} > 0) + (${#previous} > 0) + (${#file} > 0) )) -le 1 ] || die "$usage"
case "$days" in *[!0-9]* | 0*) die "--days は1以上の整数: $days" ;; esac
command -v jq >/dev/null 2>&1 || die "jq がない"

sessions=()
dropped=0
if [ -n "$file" ]; then
  [ -f "$file" ] || die "ファイルがない: $file"
  sessions=("$file")
else
  dir=""
  for at in "$PWD" "$(git rev-parse --show-toplevel 2>/dev/null)"; do
    [ -n "$at" ] || continue
    found="${HOME:-}/.claude/projects/$(jq -rn --arg p "$at" '$p | gsub("[^A-Za-z0-9]"; "-")')"
    encoded=${found##*/}
    if [ "${#encoded}" -gt 200 ]; then
      for found in "${HOME:-}/.claude/projects/${encoded:0:200}-"*; do
        ls "$found"/*.jsonl >/dev/null 2>&1 || continue
        if cat "$found"/*.jsonl | jq -R -r 'fromjson? | .cwd? // empty' 2>/dev/null | grep -xF -- "$at" >/dev/null; then dir=$found; break; fi
      done
      [ -z "$dir" ] || break
    elif ls "$found"/*.jsonl >/dev/null 2>&1; then dir=$found; break; fi
  done
  [ -n "$dir" ] || die "このリポジトリの記録がない: ${HOME:-}/.claude/projects"
  while IFS= read -r f; do
    if [ -n "$previous" ]; then previous=""; continue; fi
    if [ -n "$days" ] && [ -z "$(find "$f" -mtime "-$days")" ]; then continue; fi
    if [ "${#sessions[@]}" -ge 20 ]; then dropped=$((dropped + 1)); continue; fi
    sessions[${#sessions[@]}]=$f
    [ -n "$days" ] || break
  done < <(ls -t "$dir"/*.jsonl)
  [ "${#sessions[@]}" -gt 0 ] || die "その範囲の記録がない: $dir"
fi

extract='
def clean: gsub("[\u0000-\u001f\u007f]"; "?");
def text:
  if type == "string" then .
  elif type == "array" then map(if type == "object" then (.text // "" | tostring) else "" end) | join(" ")
  else "" end;
def short:
  ($home | rtrimstr("/")) as $h
  | if ($h | length) > 1 and startswith($h + "/") then "~" + .[($h | length):] else . end
  | clean;
def program:
  sub("^\\s+"; "")
  | until(test("^([A-Za-z_][A-Za-z0-9_]*=[A-Za-z0-9_./:@%+,-]*\\s|cd\\s+(\"[^\"$`\\\\]*\"|\u0027[^\u0027]*\u0027|[^\\s&;|\"\u0027$`\\\\(]+)\\s*(&&|;|\\n))") | not;
      sub("^([A-Za-z_][A-Za-z0-9_]*=[A-Za-z0-9_./:@%+,-]*|cd\\s+(\"[^\"$`\\\\]*\"|\u0027[^\u0027]*\u0027|[^\\s&;|\"\u0027$`\\\\(]+)\\s*(&&|;|\\n))\\s*"; ""))
  | [.[0:400] | splits("\\s+")] as $w
  | ($w[0] | sub("^.*/"; "")) as $p
  | if ($w[0] | test("^[A-Za-z0-9_./-]{1,200}$") | not) or ($p | test("^[A-Za-z0-9_.-]{1,40}$") | not)
      or ($p | test("^([sr]k[-_]|gh[pousr]_|github_pat_|glpat-|xox[a-z]-|hf_|npm_|pypi-|AKIA|ASIA|AIza|eyJ)"))
      or ($p | length >= 16 and test("[0-9]") and (test("\\.(sh|bash|py|js|mjs|cjs|ts|rb|pl)$") | not)) then "(不明)"
    elif ($p | IN("git", "gh", "npm", "pnpm", "yarn", "bun", "cargo", "go", "docker", "uv"))
      and (($w[1] // "") | IN(
        "add", "api", "audit", "auth", "bench", "bisect", "blame", "branch", "build", "check", "checkout", "cherry-pick", "ci", "clean", "clippy",
        "clone", "commit", "compose", "config", "cp", "create", "describe", "dev", "diff", "dlx", "doc", "env", "exec", "fetch", "fmt", "format",
        "generate", "get", "gc", "grep", "help", "images", "init", "inspect", "install", "issue", "kill", "lint", "list", "lock", "log", "login",
        "logs", "ls", "ls-files", "merge", "merge-base", "mod", "mv", "network", "outdated", "pack", "pip", "pr", "ps", "publish", "pull", "push",
        "python", "rebase", "reflog", "release", "remote", "remove", "repo", "reset", "restore", "rev-parse", "revert", "rm", "run", "search",
        "show", "start", "stash", "status", "stop", "submodule", "switch", "sync", "tag", "test", "tool", "typecheck", "uninstall", "update",
        "upgrade", "venv", "version", "vet", "volume", "why", "workflow", "worktree")) then "\($p) \($w[1])"
    else $p end;
def target:
  .input as $i
  | if ($i | type) != "object" then ""
    elif .name == "Bash" and ($i.command | type) == "string" then $i.command | program
    else ($i.file_path // $i.notebook_path) | if type == "string" then short else "" end end;
def kind:
  (sub("^\\s+"; "") | split("\n")[0] // "" | .[0:300]) as $l
  | if .[0:2000] | test("^\\s*exit code [0-9]+\\s+command timed out"; "i") then "時間切れ"
    elif $l | test("^exit code"; "i") then "終了コード"
    elif $l | test("^the user doesn.t want to|^user rejected"; "i") then "人が断った"
    elif $l | test("\\bhook\\b.*(error|block|denied)|(blocked|denied) by .*\\bhook\\b"; "i") then "hookが止めた"
    elif $l | test("^permission|requested permissions to|haven.t granted it|has been denied|not allowed|requires approval"; "i") then "権限で止まった"
    elif $l | test("string to replace not found|not been read yet|modified since read|matches of the string"; "i") then "編集が合わない"
    elif $l | test("timed out"; "i") then "時間切れ"
    else "そのほか" end;
def spoken:
  if test("^\\s*$") then empty
  elif test("^\\s*\\[Request interrupted by user") then "I"
  elif test("^\\s*<command-") then (if test("<command-args>\\s*[^<\\s]") then "M" else empty end)
  elif test("^\\s*<(local-command|system-reminder|task-notification|bash-)") then empty
  else "M" end;
def human:
  if .isSidechain == true or .isMeta == true or .isCompactSummary == true then empty
  else (.uuid // "line \($file) \(input_line_number)" | tostring | clean) as $key
    | [.message.content
        | if type == "string" then .
          elif type == "array" then .[] | select(type == "object" and .type == "text" and (.text | type) == "string") | .text
          else empty end
        | .[0:2000] | spoken] | unique[] | [., $key]
  end;

select(test("^\\s*$") | not)
| input_line_number as $n
| (try (fromjson
    | if type != "object" then error("shape")
      elif .type == "assistant" and (.message.content | type) == "array" then
        .message.content[] | select(type == "object" and .type == "tool_use" and (.id | type) == "string" and (.name | type) == "string")
        | ["C", .id, (.name | clean), (target | if . == "" then "-" else . end), (.input | tojson)]
      elif .type == "user" and (.message | type) == "object" then
        (.message.content | if type == "array" then .[] else empty end
          | select(type == "object" and .type == "tool_result" and .is_error == true and (.tool_use_id | type) == "string")
          | ["E", .tool_use_id, (.content | text | kind)]),
        human
      elif .type == "system" and .subtype == "compact_boundary" then ["Z", (.uuid // "line \($file) \(input_line_number)" | tostring | clean)]
      else empty end)
   catch ["S"])
| [$file, $n] + . | map(tostring) | join("\t")
'

report='
function lines(s,    a, n, i, r) {
  n = split(s, a, " ")
  for (i = 1; i <= n && i <= 8; i++) r = r (i > 1 ? " " : "") a[i]
  return n > 8 ? r " ほか" (n - 8) : r
}
function table(title, header) {
  printf "\n## %s\n%s\n", title, header
  fflush()
  cmd = "LC_ALL=C sort -t \"\t\" -k1,1nr -k2 | head -n 20"
}
BEGIN { FS = "\t" }
{ at = $1 ":" $2 }
$3 ~ /^[IMZ]$/ { if (($3, $4) in heard) next; heard[$3, $4] = 1 }
$3 == "C" {
  if ($4 in tool) next
  calls++
  tool[$4] = $5; what[$4] = $6
  k = $5 "\t" $6 "\t" $7
  same[k]++; samewhere[k] = samewhere[k] " " at
  if ($6 != "-" && $5 ~ /^(Edit|MultiEdit|Write|NotebookEdit)$/) { edit[$6]++; editwhere[$6] = editwhere[$6] " " at }
  next
}
$3 == "E" {
  if ($4 in failed) next
  failed[$4] = 1; errors++
  if ($5 == "人が断った") refused++
  k = $5 "\t" ($4 in tool ? tool[$4] "\t" what[$4] : "?\t-")
  bad[k]++; badwhere[k] = badwhere[k] " " at
  next
}
$3 == "I" { stopped++; stops = stops " " at; next }
$3 == "M" { said++; saidwhere = saidwhere " " at; next }
$3 == "Z" { compact++; next }
$3 == "S" { skipped++; next }
END {
  printf "\n人の発言 %d、ツールの呼び出し %d、失敗 %d、人が断った %d、人が止めた %d、文脈の圧縮 %d、読めなかった行 %d\n", said, calls, errors, refused, stopped, compact, skipped
  table("失敗（種類とツール別、上位20件）", "回数\t種類\tツール\t対象\t場所")
  for (k in bad) printf "%d\t%s\t%s\n", bad[k], k, lines(badwhere[k]) | cmd
  close(cmd)
  table("同じ呼び出しの繰り返し（3回以上、上位20件）", "回数\tツール\t対象\t場所")
  for (k in same) if (same[k] >= 3) { split(k, p, "\t"); printf "%d\t%s\t%s\t%s\n", same[k], p[1], p[2], lines(samewhere[k]) | cmd }
  close(cmd)
  table("何度も書き直したファイル（5回以上、上位20件）", "回数\t対象\t場所")
  for (k in edit) if (edit[k] >= 5) printf "%d\t%s\t%s\n", edit[k], k, lines(editwhere[k]) | cmd
  close(cmd)
  printf "\n## 人が止めた場所\n%s\n", (stops == "" ? "なし" : substr(stops, 2))
  printf "\n## 人の発言の場所\n%s\n", (saidwhere == "" ? "なし" : substr(saidwhere, 2))
}
'

echo "# 振り返りの手がかり"
echo "場所は「記録の番号:行」。本文は出さないので、要る行だけを開いて読む"
files=()
for s in "${sessions[@]}"; do
  files[${#files[@]}]=$s
  while IFS= read -r sub; do
    [ -n "$sub" ] && files[${#files[@]}]=$sub
  done < <(find "${s%.jsonl}" -type f -name '*.jsonl' 2>/dev/null | LC_ALL=C sort)
done
i=0
for f in "${files[@]}"; do i=$((i + 1)); printf '記録 %s\t%s\n' "$i" "$f"; done
[ "$dropped" = 0 ] || echo "古い $dropped 件のセッションは読んでいない（新しい20件まで）"

i=0
for f in "${files[@]}"; do
  i=$((i + 1))
  jq -R -r --arg home "${HOME:-}" --arg file "$i" "$extract" <"$f" 2>/dev/null || echo "記録 $i を最後まで読めなかった" >&2
done | LC_ALL=C awk "$report"
