#!/usr/bin/env bash
set -u -o pipefail

die() { echo "$1" >&2; exit 2; }
usage="使い方: report.sh [--days N] [記録のディレクトリ]"

days=7
dir=""
while [ $# -gt 0 ]; do
  case "$1" in
    --days) [ $# -ge 2 ] || die "$usage"; days=$2; shift 2 ;;
    -h | --help) echo "$usage"; exit 0 ;;
    -*) die "知らないオプション: $1（${usage}）" ;;
    *) [ -z "$dir" ] || die "$usage"; dir=$1; shift ;;
  esac
done
case "$days" in "" | *[!0-9]* | 0*) die "--days は1以上の整数: $days" ;; esac
dir=${dir:-${HOME:-}/.claude/projects}
command -v jq >/dev/null 2>&1 || die "jq がない"
[ -d "$dir" ] || die "ディレクトリがない: $dir"

files=$(find "$dir/" -type f -name '*.jsonl' | LC_ALL=C sort)
[ -n "$files" ] || die "記録（*.jsonl）がない: $dir"
count=$(printf '%s\n' "$files" | wc -l | tr -d ' ')
since=$(jq -rn --argjson d "$days" '(now - $d * 86400) | if . < 0 then 0 else . end | todate | .[0:19]') || die "期間を計算できない"

extract='
def clean: gsub("[\u0000-\u001f\u007f]"; "?");
def tilde:
  ($home | rtrimstr("/")) as $h
  | if ($h | length) > 1 then
      (if . == $h or startswith($h + "/") then "~" + .[($h | length):] else . end)
      | gsub(($h | gsub("[^A-Za-z0-9]"; "-")) + "(?=[-/]|$)"; "~")
    else . end
  | sub("^/(Users|home)/[^/]+"; "~")
  | clean;
def ident: if type == "string" and test("^[A-Za-z0-9_.:@/-]{1,100}$") then . else "(不明)" end;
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
def num: if . == null then 0 elif type == "number" then . else error("shape") end;
def size:
  if type == "string" then length
  elif type == "array" then map(size) | add // 0
  elif type == "object" then (.content // .text // "") | size
  else 0 end;
def stamp:
  .timestamp
  | if type == "string" and test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}") then .[0:19]
    else error("shape") end;
def day: (. + "Z") | fromdateiso8601 | strflocaltime("%Y-%m-%d");
def side: if .isSidechain == true then "sub" else "main" end;
def cwd: if (.cwd | type) == "string" then ["P", (.cwd | tilde)] else empty end;

def assistant:
  if (.message | type) != "object" then error("shape") else . end
  | stamp as $t
  | if $t < $since then empty else
      side as $side
      | (.message.model | ident) as $model
      | (if .message.model == "<synthetic>" then empty
         elif (.message.usage | type) == "object" then
           .message.usage as $u
           | ["U",
              (if .message.id != null or .requestId != null then "\(.message.id) \(.requestId)"
               else .uuid // "line \($file) \(input_line_number)" end | tostring | clean),
              ($t | day), $model, $side,
              ($u.input_tokens | num), ($u.output_tokens | num),
              ($u.cache_creation_input_tokens | num), ($u.cache_read_input_tokens | num)]
         else empty end),
        (.message.content | if type == "array" then .[] else empty end
         | select(type == "object" and .type == "tool_use" and (.id | type) == "string")
         | ["C", (.id | clean), $model, $side, (.name | ident),
            (if .name == "Read" and (.input | type) == "object" and (.input.file_path | type) == "string"
             then .input.file_path | tilde
             elif .name == "Bash" and (.input | type) == "object" and (.input.command | type) == "string"
             then .input.command | program else "" end)])
    end;

def user:
  if (.message | type) != "object" then error("shape") else . end
  | .message.content
  | if type == "array" then .[] else empty end
  | select(type == "object" and .type == "tool_result" and (.tool_use_id | type) == "string")
  | ["R", (.tool_use_id | clean), (.content | size)];

def attachment:
  if (.attachment | type) != "object" then error("shape") else . end
  | stamp as $t
  | side as $side
  | (.uuid // "line \($file) \(input_line_number)" | tostring | clean) as $key
  | .attachment
  | if $t < $since then empty
    elif .type == "hook_additional_context" then ["H", $key, $side, (.hookName // .hookEvent | ident), (.content | size)]
    elif .type == "hook_success" and (.hookEvent == "SessionStart" or .hookEvent == "UserPromptSubmit")
      then ["H", $key, $side, (.hookName // .hookEvent | ident), (.content | size)]
    elif .type == "hook_blocking_error"
      then ["H", $key, $side, (.hookName // .hookEvent | ident), (.blockingError | if type == "object" then .blockingError else . end | size)]
    elif .type == "nested_memory" then ["H", $key, $side, "nested_memory", (.content | size)]
    else empty end;

def records:
  fromjson
  | if type != "object" or (.type | type) != "string" then error("shape") else . end
  | cwd,
    (if .type == "assistant" then assistant
     elif .type == "user" then user
     elif .type == "attachment" then attachment
     elif (.type | IN("system", "summary", "file-history-snapshot", "queue-operation", "progress", "last-prompt",
                      "custom-title", "ai-title", "agent-name", "mode", "permission-mode", "pr-link", "tag")) then empty
     else ["K"] end);

select(test("^\\s*$") | not)
| (try [records] catch [["S"]])
| .[]
| map(tostring) | join("\t")
'

report='
function num(n,    s, r) {
  s = sprintf("%.0f", n)
  r = ""
  while (length(s) > 3) { r = "," substr(s, length(s) - 2) r; s = substr(s, 1, length(s) - 3) }
  return s r
}
function open(title, header, order) {
  printf "\n## %s\n%s\n", title, header
  fflush()
  cmd = "LC_ALL=C sort -t \"\t\" " order " | cut -f 4-"
}
function add(table, name, side, k,    i, g) {
  g = table SUBSEP name SUBSEP side
  groups[g] = 1
  for (i = 1; i <= 4; i++) sum[g, i] += val[k, i]
}
function tokens(table, title, label, order,    g, p, t, i, line) {
  open(title, sprintf("%14s %14s %14s %14s %s %s", "input", "output", "cache_write", "cache_read", (table == "model" ? " edits  who " : "who "), label), order)
  for (g in groups) {
    split(g, p, SUBSEP)
    if (p[1] != table) continue
    t = 0
    line = ""
    for (i = 1; i <= 4; i++) { t += sum[g, i]; line = line sprintf("%14s ", num(sum[g, i])) }
    if (table == "model") line = line sprintf("%6s  ", num(edits[p[2], p[3]]))
    printf "%.0f\t%s\t%s\t%s%-4s %s\n", t, p[2], p[3], line, p[3], p[2] | cmd
  }
  close(cmd)
}
BEGIN { FS = "\t" }
$1 == "F" { file++; next }
$1 == "E" { unreadable++; next }
$1 == "S" { skipped++; next }
$1 == "K" { unknown++; next }
$1 == "P" { if (!(file in project)) project[file] = $2; next }
$1 == "U" {
  k = $2
  if (!(k in day)) { day[k] = $3; model[k] = $4; who[k] = $5; home[k] = file }
  if ($3 < day[k]) day[k] = $3
  if ($5 == "main") who[k] = "main"
  for (i = 1; i <= 4; i++) if ($(i + 5) + 0 > val[k, i]) val[k, i] = $(i + 5) + 0
  next
}
$1 == "C" {
  k = $2
  if (!(k in tool)) { cmodel[k] = $3; cwho[k] = $4; tool[k] = $5; path[k] = $6 }
  if ($4 == "main") cwho[k] = "main"
  next
}
$1 == "R" { if ($3 + 0 >= result[$2]) result[$2] = $3 + 0; next }
$1 == "H" {
  if (!($2 in seen)) { seen[$2] = 1; n = $4 SUBSEP $3; hooks[n]++; hooksize[n] += $5 }
  next
}
END {
  for (k in tool) {
    t = tool[k]
    tools[t] = 1
    calls[t, cwho[k]]++
    chars[t] += result[k]
    if (t ~ /^(Edit|Write|MultiEdit|NotebookEdit)$/) edits[cmodel[k], cwho[k]]++
    if (t == "Bash") { prog = path[k] == "" ? "(不明)" : path[k]; runs[prog, cwho[k]]++; output[prog] += result[k]; ran[prog]++ }
    else if (path[k] != "") { reads[path[k], cwho[k]]++; total[path[k]]++ }
  }
  for (k in day) {
    responses++
    add("model", model[k], who[k], k)
    add("project", (home[k] in project) ? project[home[k]] : "(不明)", who[k], k)
    add("day", day[k], who[k], k)
  }
  printf "Claude Code の使用量: 直近 %s 日、記録 %s ファイル、API応答 %s 件（main は本体、sub はサブエージェント）\n", days, count, num(responses)

  tokens("model", "モデル別", "model", "-k1,1nr -k2,2 -k3,3")
  tokens("project", "プロジェクト別", "project", "-k1,1nr -k2,2 -k3,3")
  tokens("day", "日別", "day", "-k2,2 -k3,3")

  open("ツール別", sprintf("%7s %7s %7s %14s  %s", "main", "sub", "calls", "result_chars", "tool"), "-k1,1nr -k2,2")
  for (t in tools) {
    m = calls[t, "main"] + 0; s = calls[t, "sub"] + 0
    printf "%.0f\t%s\t-\t%7s %7s %7s %14s  %s\n", chars[t], t, num(m), num(s), num(m + s), num(chars[t]), t | cmd
  }
  close(cmd)

  open("Bash の内訳（結果の文字数の順、上位15件）", sprintf("%7s %7s %7s %14s  %s", "main", "sub", "calls", "result_chars", "command"), "-k1,1nr -k2,2")
  cmd = "LC_ALL=C sort -t \"\t\" -k1,1nr -k2,2 | head -n 15 | cut -f 4-"
  for (prog in ran) printf "%.0f\t%s\t-\t%7s %7s %7s %14s  %s\n", output[prog], prog, num(runs[prog, "main"]), num(runs[prog, "sub"]), num(ran[prog]), num(output[prog]), prog | cmd
  close(cmd)

  open("何度も読まれたファイル（Read が2回以上、上位10件）", sprintf("%7s %7s %7s  %s", "main", "sub", "reads", "file"), "-k1,1nr -k2,2")
  cmd = "LC_ALL=C sort -t \"\t\" -k1,1nr -k2,2 | head -n 10 | cut -f 4-"
  for (f in total) {
    if (total[f] < 2) continue
    printf "%d\t%s\t-\t%7s %7s %7s  %s\n", total[f], f, num(reads[f, "main"]), num(reads[f, "sub"]), num(total[f]), f | cmd
  }
  close(cmd)

  any = 0
  for (n in hooks) any = 1
  if (any) {
    open("足された文脈（hook など）", sprintf("%7s %14s %s %s", "times", "chars", "who ", "source"), "-k1,1nr -k2,2 -k3,3")
    for (n in hooks) {
      split(n, p, SUBSEP)
      printf "%.0f\t%s\t%s\t%7s %14s %-4s %s\n", hooksize[n], p[1], p[2], num(hooks[n]), num(hooksize[n]), p[2], p[1] | cmd
    }
    close(cmd)
  } else {
    printf "\n## 足された文脈（hook など）\n記録からは取れませんでした\n"
  }

  printf "\n飛ばした行（壊れている・形が違う）: %d\n知らない種類の行: %d\n", skipped, unknown
  if (unreadable) printf "読めなかったファイル: %d\n", unreadable
}
'

n=0
printf '%s\n' "$files" | while IFS= read -r f; do
  n=$((n + 1))
  echo F
  jq -R -r --arg home "${HOME:-}" --arg since "$since" --arg file "$n" "$extract" <"$f" 2>/dev/null || echo E
done | LC_ALL=C awk -v days="$days" -v count="$count" "$report"
