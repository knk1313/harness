#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
script="$root/scripts/retro/signals.sh"
work=$(tmpdir)
export HOME="$work/home"
mkdir -p "$HOME"
work=$(cd "$work" && pwd -P)

call() { jq -cn --arg id "$1" --arg name "$2" --argjson input "$3" '{type:"assistant",message:{content:[{type:"tool_use",id:$id,name:$name,input:$input}]}}'; }
fail() { jq -cn --arg id "$1" --arg text "$2" '{type:"user",message:{content:[{type:"tool_result",tool_use_id:$id,is_error:true,content:$text}]}}'; }
pass() { jq -cn --arg id "$1" '{type:"user",message:{content:[{type:"tool_result",tool_use_id:$id,content:"SECRETBODY"}]}}'; }
say() { jq -cn --arg text "$1" --argjson more "${2:-{\}}" '{type:"user",message:{content:$text}} + $more'; }
bash_() { call "$1" Bash "$(jq -cn --arg c "$2" '{command:$c}')"; }
run() { out=$(bash "$script" "$@" 2>"$work/err"); code=$?; }
has() { grep -qF -- "$1" <<<"$out"; }
row() { grep -qxF -- "$(printf "$1")" <<<"$out"; }

group "引数"
run --days 0
it "exits 2 when --days is not a positive integer" '[ "$code" = 2 ]'
run --bogus
it "exits 2 on an unknown option" '[ "$code" = 2 ]'
run "$work/none.jsonl"
it "exits 2 when the file does not exist" '[ "$code" = 2 ]'
run --days 3 "$work/none.jsonl"
it "exits 2 when both a period and a file are given" '[ "$code" = 2 ]'
run --days 3 --previous
it "exits 2 when both a period and --previous are given" '[ "$code" = 2 ]'

log="$work/s.jsonl"
{
  say "fix the login SECRETWORD"
  bash_ a1 "FOO=1 git push origin main --token=SECRETARG"
  fail a1 "Permission to use Bash has been denied."
  bash_ a2 "npm test"; fail a2 "Exit code 1 SECRETBODY"
  bash_ a3 "npm test"; fail a3 "Exit code 1"
  bash_ a4 "npm test"; pass a4
  call a5 Edit "{\"file_path\":\"$HOME/app/x.ts\",\"old_string\":\"a\"}"; fail a5 "String to replace not found in file."
  call a6 Write '{"file_path":"/x"}'; fail a6 "The user doesn't want to proceed with this tool use."
  say "[Request interrupted by user]"
  say "no, use the other one"
  say "<command-name>/clear</command-name>"
  say "continued summary" '{"isCompactSummary":true}'
  say "injected" '{"isMeta":true}'
  echo '{"type":"system","subtype":"compact_boundary"}'
  echo '{broken'
} > "$log"
run "$log"

group "数と種類"
it "counts messages, calls, failures, refusals, interruptions, compactions, and unreadable lines" \
  '[ "$code" = 0 ] && has "人の発言 2、ツールの呼び出し 6、失敗 5、人が断った 1、人が止めた 1、文脈の圧縮 1、読めなかった行 1"'
it "groups failures by kind, tool, and target, with the record number and line" 'row "2\t終了コード\tBash\tnpm test\t1:5 1:7"'
it "names a permission stop apart from an ordinary failure" 'row "1\t権限で止まった\tBash\tgit push\t1:3"'
it "names an edit that did not match" 'row "1\t編集が合わない\tEdit\t~/app/x.ts\t1:11"'
it "names a call that the user refused" 'row "1\t人が断った\tWrite\t/x\t1:13"'
it "lists a call repeated three times with the same input" 'row "3\tBash\tnpm test\t1:4 1:6 1:8"'
it "gives the lines of what the user said, without command tags, summaries, and injected text" 'awk "/^## 人の発言の場所/{getline;print}" <<<"$out" | grep -qx "1:1 1:15"'
it "gives the lines where the user interrupted" 'awk "/^## 人が止めた場所/{getline;print}" <<<"$out" | grep -qx "1:14"'

group "本文を出さない"
it "prints no message text, tool output, or command arguments, because records hold secrets" '! has SECRET'
for i in 1 2 3; do bash_ q$i 'TOKEN="SECRETVALUE" SECRETX=$(cat SECRETFILE) run'; done > "$log"; run "$log"
it "prints a placeholder when the program name cannot be read safely" 'row "3\tBash\t(不明)\t1:1 1:2 1:3" && ! has SECRET'

{ bash_ f1 "cd /SECRET && npm test"; fail f1 "Exit code 1
permission denied: hook error, timed out"; } > "$log"; run "$log"
it "calls a failed command an exit code even when its output mentions permissions, hooks, or timeouts" 'row "1\t終了コード\tBash\tnpm test\t1:2"'
it "names the program after a leading cd, without the folder" '! has "SECRET"'

group "書き直しの数え方"
for i in 1 2 3 4 5; do call e$i Edit "{\"file_path\":\"/y\",\"old_string\":\"$i\"}"; done > "$log"
cat "$log" "$log" > "$log.2"; run "$log.2"
it "lists a file edited five times, and counts a call once when a resumed session repeats it" \
  'row "5\t/y\t1:1 1:2 1:3 1:4 1:5" && has "ツールの呼び出し 5、"'
it "does not list different edits of one file as the same call repeated" '! grep -q "Edit" <<<"$(sed -n "/^## 同じ呼び出し/,/^## 何度も/p" <<<"$out")"'

group "記録の探し方"
repo="$work/my repo.x"; mkdir -p "$repo/sub"; (cd "$repo" && git init -q .)
store="$HOME/.claude/projects/$(printf '%s' "$repo" | sed 's/[^A-Za-z0-9]/-/g')"
cd "$repo"; run
it "exits 2 and says so when the repository has no record" '[ "$code" = 2 ] && grep -q "記録がない" "$work/err"'
mkdir -p "$store/new/subagents"
say one > "$store/old.jsonl"; touch -t 202001010000 "$store/old.jsonl"
{ say one; say two; } > "$store/new.jsonl"
bash_ z1 "ls" > "$store/new/subagents/agent-1.jsonl"
run
it "reads the newest session of the current folder by default" '[ "$code" = 0 ] && has "人の発言 2、" && ! has "old.jsonl"'
it "reads the subagents of that session too" 'has "ツールの呼び出し 1、" && has "agent-1.jsonl"'
run --previous
it "with --previous, skips the newest session, which is the retro itself when it was started in a new session" 'has "old.jsonl" && ! has "new.jsonl"'
cd "$repo/sub"; run
it "falls back to the repository root when the folder itself has no record" '[ "$code" = 0 ] && has "new.jsonl"'
run --days 7
it "with --days, leaves out sessions older than that" 'has "new.jsonl" && ! has "old.jsonl"'
for i in $(seq 1 21); do say x > "$store/m$i.jsonl"; done; run --days 7
it "reads at most twenty sessions and says how many it left out" 'has "古い 2 件のセッションは読んでいない"'
cd "$root"

group "macOS で動く書き方"
it "uses no GNU-only option or bash 4 syntax" \
  '! grep -qE "date +-d|stat +-c|-printf|readlink +-f|declare +-A|mapfile|readarray|\\$\{[A-Za-z_]+(,,|\^\^)|gensub|asorti" "$script"'

finish
