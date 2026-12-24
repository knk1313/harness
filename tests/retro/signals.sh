#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
script="$root/scripts/retro/signals.sh"
work=$(tmpdir)
export HOME="$work/home"
mkdir -p "$HOME"
none='{}'
work=$(cd "$work" && pwd -P)

call() { jq -cn --arg id "$1" --arg name "$2" --argjson input "$3" '{type:"assistant",message:{content:[{type:"tool_use",id:$id,name:$name,input:$input}]}}'; }
fail() { jq -cn --arg id "$1" --arg text "$2" '{type:"user",message:{content:[{type:"tool_result",tool_use_id:$id,is_error:true,content:$text}]}}'; }
pass() { jq -cn --arg id "$1" '{type:"user",message:{content:[{type:"tool_result",tool_use_id:$id,content:"SECRETBODY"}]}}'; }
say() { jq -cn --arg text "$1" --argjson more "${2:-$none}" '{type:"user",message:{content:$text}} + $more'; }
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

{ bash_ g1 'PASS=my\ SECRET1 psql'; bash_ g2 'KEYS=(SECRET2 SECRET3) run'; bash_ g3 'npm SECRET4-Token'; bash_ g4 'git sk-SECRET5'; } > "$log"; fail g1 x >> "$log"; fail g2 x >> "$log"; fail g3 x >> "$log"; fail g4 x >> "$log"; run "$log"
it "keeps the pieces of an escaped or array assignment, and a second word that is not a plain subcommand, out of the output" \
  '[ "$code" = 0 ] && ! has SECRET && row "2\tそのほか\tBash\t(不明)\t1:5 1:6"'

{ bash_ s1 'cd "/SECRET; SECRET2 plan" && make'; bash_ s2 'sk-ant-api03-SECRET'; } > "$log"; fail s1 x >> "$log"; fail s2 x >> "$log"; run "$log"
it "reads past a quoted folder with separators in it, and shows neither the folder nor a key typed as a command" \
  '! has SECRET && row "1\tそのほか\tBash\tmake\t1:3" && row "1\tそのほか\tBash\t(不明)\t1:4"'

: > "$log"
for k in glpat-SECRETabc hf_SECRETabc npm_SECRETabc sk_live_SECRETabc ASIASECRET eyJSECRET.abc aSECRETb4c5d6e7f8g9 "git mysecretword"; do bash_ k1 "$k" >> "$log"; fail k1 x >> "$log"; done; run "$log"
it "hides a word shaped like a key and a word after git that is not a known subcommand" '[ "$code" = 0 ] && ! has SECRET && ! has mysecretword'
it "decides what is safe to print in the same way as the usage report" '
  part() { awk "/^def program:/{f=1} f{print} f&&/end;\$/{exit}" "$1"; }
  [ -n "$(part "$script")" ] && [ "$(part "$script")" = "$(part "$root/scripts/usage/report.sh")" ]'

group "失敗の種類"
kindof() { { bash_ k1 make; fail k1 "$1"; } > "$log"; run "$log"; row "1\t$2\tBash\tmake\t1:2"; }
it "takes the output of a failed command as an exit code, whatever words are in it" '
  kindof "Exit code 1
src/useHook.ts: error TS2304" 終了コード && kindof "Exit code 255
Permission denied (publickey)" 終了コード && kindof "Exit code 1
AssertionError: user rejected" 終了コード && has "人が断った 0" && kindof "Exit code 28
Connection timeout" 終了コード'
it "names a command that ran out of time" 'kindof "Exit code 143
Command timed out after 2m 0s" 時間切れ && kindof "Command timed out after 2m" 時間切れ'
it "names a call that was waiting for permission" 'kindof "Claude requested permissions to use Bash, but you haven'"'"'t granted it yet." 権限で止まった'
{ bash_ d1 make; fail d1 "Exit code 1"; fail d1 "Exit code 1"; } > "$log"; run "$log"
it "counts a failure once when a resumed session repeats it" 'has "失敗 1、"'
it "names a stop by a hook" 'kindof "PreToolUse:Bash hook error: [guard.sh]: no" hookが止めた'

group "人の発言の見分け方"
blocks() { jq -cn --argjson c "$1" --argjson more "${2:-$none}" '{type:"user",message:{content:$c}} + $more'; }
{
  blocks '[{"type":"text","text":"<system-reminder>x</system-reminder>"},{"type":"text","text":"no, not that"}]'
  say "<command-name>/x</command-name><command-args>redo it</command-args>"
  say "<command-name>/x</command-name><command-args></command-args>"
  blocks '[{"type":"tool_result","tool_use_id":"q","content":"y"},{"type":"text","text":"stop there"}]'
  blocks '[{"type":"tool_result","tool_use_id":"q","content":"y"}]'
  say "work of a subagent" '{"isSidechain":true}'
  say "again" '{"uuid":"u1"}'; say "again" '{"uuid":"u1"}'
} > "$log"; run "$log"
it "finds what the user said next to injected text, after a command name, and next to a tool result" \
  'awk "/^## 人の発言の場所/{getline;print}" <<<"$out" | grep -qx "1:1 1:2 1:4 1:7"'
it "leaves out the prompts of subagents, and counts a copied message once" 'has "人の発言 4、"'

group "長い入力"
{ jq -Rsc '{type:"assistant",message:{content:[{type:"tool_use",id:"h1",name:"Bash",input:{command:("cat > f <<X\n" + .)}}]}}' < <(awk 'BEGIN{for(i=0;i<60000;i++) printf "word %d\n", i}'); fail h1 x; } > "$log"
started=$SECONDS; run "$log"
it "reads a long heredoc in seconds, because only the first words are split" '[ $((SECONDS - started)) -lt 10 ] && row "1\tそのほか\tBash\tcat\t1:2"'

group "書き直しの数え方"
for i in 1 2 3 4 5; do call e$i Edit "{\"file_path\":\"/y\",\"old_string\":\"$i\"}"; done > "$log"
cat "$log" "$log" > "$log.2"; run "$log.2"
it "lists a file edited five times, and counts a call once when a resumed session repeats it" \
  'row "5\t/y\t1:1 1:2 1:3 1:4 1:5" && has "ツールの呼び出し 5、"'
it "does not list different edits of one file as the same call repeated" '! grep -q "Edit" <<<"$(sed -n "/^## 同じ呼び出し/,/^## 何度も/p" <<<"$out")"'

for i in 1 2 3 4; do call n$i Edit "{\"file_path\":\"/four\",\"old_string\":\"$i\"}"; done > "$log"
for i in 1 2; do bash_ m$i "make x"; done >> "$log"
for i in 1 2 3 4 5; do call w$i NotebookEdit "{\"notebook_path\":\"/n$i.ipynb\"}"; done >> "$log"; run "$log"
it "leaves out four edits and two repeats, which are ordinary" '! has "/four" && ! has "make"'
it "tells notebooks apart by their path" '! sed -n "/^## 何度も/,/^## 人が/p" <<<"$out" | grep -qE "^[0-9]"'
{ call o1 Read "$(jq -cn --arg p "${HOME}2/a	b" '{file_path:$p}')"; fail o1 x; } > "$log"; run "$log"
it "shortens only the home folder itself, and keeps a tab in a name from breaking the table" 'row "1\tそのほか\tRead\t${HOME}2/a?b\t1:2"'

group "記録の探し方"
repo="$work/my repo.x"; mkdir -p "$repo/sub"; (cd "$repo" && git init -q .)
store="$HOME/.claude/projects/$(printf '%s' "$repo" | sed 's/[^A-Za-z0-9]/-/g')"
cd "$repo"; run
it "exits 2 and says so when the repository has no record" '[ "$code" = 2 ] && grep -q "記録がない" "$work/err"'
ago=$(jq -rn 'now - 9 * 86400 | strftime("%Y%m%d%H%M")')
mkdir -p "$store/z-new/subagents"
say one > "$store/a-old.jsonl"; touch -t "$ago" "$store/a-old.jsonl"
{ say one; say two; } > "$store/z-new.jsonl"
bash_ z1 "ls" > "$store/z-new/subagents/agent-1.jsonl"
run
it "reads the newest session of the current folder by default" '[ "$code" = 0 ] && has "人の発言 2、" && ! has "a-old.jsonl"'
it "reads the subagents of that session too" 'has "ツールの呼び出し 1、" && has "agent-1.jsonl"'
run --previous
it "with --previous, skips the newest session, which is the retro itself when it was started in a new session" 'has "a-old.jsonl" && ! has "z-new.jsonl"'
cd "$repo/sub"; run
it "falls back to the repository root when the folder itself has no record" '[ "$code" = 0 ] && has "z-new.jsonl"'
run --days 7
it "with --days, leaves out sessions older than that" 'has "z-new.jsonl" && ! has "a-old.jsonl"'
say x > "$store/mid.jsonl"; touch -t "$(jq -rn 'now - 3 * 86400 | strftime("%Y%m%d%H%M")')" "$store/mid.jsonl"; run --days 7
it "with --days, reads a session from three days ago" 'has "mid.jsonl"'
for i in $(seq 1 21); do say x > "$store/m$i.jsonl"; done; run --days 7
it "reads at most twenty sessions and says how many it left out" 'has "古い 3 件のセッションは読んでいない"'
cd "$root"

long="$work/$(printf 'n%.0s' $(seq 1 100))/$(printf 'm%.0s' $(seq 1 100))"; mkdir -p "$long"
cut=$(printf '%s' "$long" | sed 's/[^A-Za-z0-9]/-/g' | cut -c1-200)
mkdir -p "$HOME/.claude/projects/$cut-other" "$HOME/.claude/projects/$cut-right"
say x "$(jq -cn '{cwd:"/elsewhere"}')" > "$HOME/.claude/projects/$cut-other/wrong.jsonl"
say x "$(jq -cn --arg c "$long" '{cwd:$c}')" | awk '{for (i = 0; i < 20000; i++) print}' > "$HOME/.claude/projects/$cut-right/right.jsonl"
cd "$long"; run; cd "$root"
it "finds the record of a long path, whose folder name Claude Code cuts at 200 characters and ends with a hash, by the folder written in the record, however long the record is" \
  '[ "$code" = 0 ] && has "right.jsonl" && ! has "wrong.jsonl"'

group "macOS で動く書き方"
it "runs awk in the C locale, because the awk of macOS takes two different Japanese words for the same one in other locales" \
  '[ "$(grep -c "awk \"\$report\"" "$script")" = 1 ] && grep -q "LC_ALL=C awk \"\$report\"" "$script"'
it "uses no GNU-only option or bash 4 syntax" \
  '! grep -qE "date +-d|stat +-c|-printf|readlink +-f|declare +-A|mapfile|readarray|\\$\{[A-Za-z_]+(,,|\^\^)|gensub|asorti" "$script"'

finish
