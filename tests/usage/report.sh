#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
script="$root/scripts/usage/report.sh"
tmp=$(tmpdir)
home=/Users/someone

line() { jq -cn "$@"; }
asst() {
  line --arg id "$1" --arg req "$2" --arg model "$3" --argjson u "$4" --argjson content "${5:-[]}" \
    --arg ts "${6:-2026-12-20T03:00:00.123Z}" --argjson side "${7:-false}" --arg cwd "${8:-$home/dev/app}" \
    '{type:"assistant",uuid:($id+$req+($content|tostring)),requestId:$req,timestamp:$ts,isSidechain:$side,cwd:$cwd,
      message:{id:$id,role:"assistant",model:$model,content:$content,usage:$u}}'
}
usage() { printf '{"input_tokens":%s,"output_tokens":%s,"cache_creation_input_tokens":%s,"cache_read_input_tokens":%s}' "$@"; }
call() { line --arg id "$1" --arg name "$2" --argjson input "$3" '[{type:"tool_use",id:$id,name:$name,input:$input}]'; }
result() {
  line --arg id "$1" --argjson content "$2" --argjson side "${3:-false}" \
    '{type:"user",uuid:("r"+$id),timestamp:"2026-12-20T03:00:01Z",isSidechain:$side,cwd:"/Users/someone/dev/app",
      message:{role:"user",content:[{type:"tool_result",tool_use_id:$id,content:$content}]}}'
}
hook() {
  line --arg uuid "$1" --argjson a "$2" '{type:"attachment",uuid:$uuid,timestamp:"2026-12-20T03:00:02Z",isSidechain:false,attachment:$a}'
}
run() {
  out=$(HOME="$home" TZ=JST-9 TMPDIR="$tmp" bash "$script" "$@" 2>"$tmp/err")
  code=$?
}
all() { run --days 36500 "$1"; }
section() { awk -v h="## $1" 'index($0,"## ")==1{f=index($0,h)==1;next} f' <<<"$out"; }
row() { section "$1" | awk '{$1=$1;print}' | grep -qxF -- "$2"; }

group "引数"
empty=$(tmpdir)
run --days 0 "$empty"
it "exits 2 when --days is not a positive integer" '[ "$code" = 2 ]'
run --days
it "exits 2 when --days has no value" '[ "$code" = 2 ]'
run --bogus
it "exits 2 on an unknown option" '[ "$code" = 2 ]'
run "$empty/none"
it "exits 2 when the directory does not exist" '[ "$code" = 2 ]'
run "$empty"
it "exits 2 and says so when there is no jsonl file" '[ "$code" = 2 ] && grep -q "jsonl" "$tmp/err"'
d=$(tmpdir); mkdir -p "$d/.claude/projects/p"
asst m1 q1 claude-a "$(usage 1 2 3 4)" > "$d/.claude/projects/p/s.jsonl"
out=$(HOME="$d" bash "$script" --days 36500); code=$?
it "reads ~/.claude/projects when no directory is given" '[ "$code" = 0 ] && row "モデル別" "1 2 3 4 0 main claude-a"'

group "重複の除去"
d=$(tmpdir); mkdir -p "$d/p/s1/subagents"
{
  asst m1 q1 claude-a "$(usage 100 1 200 300)" '[{"type":"text","text":"x"}]'
  asst m1 q1 claude-a "$(usage 100 50 200 300)" "$(call t1 Read '{"file_path":"/Users/someone/dev/app/a.ts"}')"
  asst m1 q1 claude-a "$(usage 100 50 200 300)" "$(call t2 Bash '{"command":"ls"}')"
  asst m1 q2 claude-a "$(usage 1 1 1 1)"
  asst m2 q1 claude-a "$(usage 2 2 2 2)"
} > "$d/p/s1.jsonl"
all "$d"
it "counts one API response once when it is split over lines with the same message id and request id, taking the largest value of each field" \
  'row "モデル別" "103 53 203 303 0 main claude-a"'
it "still counts every tool call of a response that is split over lines" 'row "ツール別" "1 0 1 0 Read" && row "ツール別" "1 0 1 0 Bash"'
cp "$d/p/s1.jsonl" "$d/p/resumed.jsonl"
all "$d"
it "counts a response and its tool calls once when a resumed session copies them into another file" \
  'row "モデル別" "103 53 203 303 0 main claude-a" && row "ツール別" "1 0 1 0 Read"'
asst m1 q1 claude-a "$(usage 100 50 200 300)" '[]' 2026-12-20T03:00:00Z true > "$d/p/aaa-fork.jsonl"
all "$d"
it "counts a response as main when any copy of it is outside a sidechain, whatever the file order" \
  'row "モデル別" "103 53 203 303 0 main claude-a" && ! section "モデル別" | grep -q " sub "'

group "本体とサブエージェント"
d=$(tmpdir); mkdir -p "$d/p/s1/subagents"
asst m1 q1 claude-heavy "$(usage 10 20 30 40)" "$(call t1 Edit '{"file_path":"/x","old_string":"a","new_string":"b"}')" > "$d/p/s1.jsonl"
asst m2 q2 claude-light "$(usage 1 2 3 4)" "$(call t2 Write '{"file_path":"/y","content":"c"}')" 2026-12-20T04:00:00Z true > "$d/p/s1/subagents/agent-1.jsonl"
all "$d"
it "includes subagent files in nested folders and shows them apart as sub" \
  'row "モデル別" "10 20 30 40 1 main claude-heavy" && row "モデル別" "1 2 3 4 1 sub claude-light"'
it "shows the edits column as the number of Edit, Write, MultiEdit, and NotebookEdit calls of that model, so implementing on a heavy model is visible" \
  'row "モデル別" "10 20 30 40 1 main claude-heavy"'
it "splits the project and day tables into main and sub too" \
  'row "プロジェクト別" "10 20 30 40 main ~/dev/app" && row "プロジェクト別" "1 2 3 4 sub ~/dev/app" && row "日別" "1 2 3 4 sub 2026-12-20"'
it "orders the model table by total tokens, largest first" '[ "$(section "モデル別" | grep -n claude-heavy | cut -d: -f1)" -lt "$(section "モデル別" | grep -n claude-light | cut -d: -f1)" ]'

group "日付と期間"
d=$(tmpdir)
recent=$(jq -rn 'now - 3600 | todate'); old=$(jq -rn 'now - 10*86400 | todate')
{
  asst m1 q1 claude-a "$(usage 1 1 1 1)" '[]' "$recent"
  asst m2 q2 claude-a "$(usage 5 5 5 5)" '[]' "$old"
} > "$d/s.jsonl"
run "$d"
it "covers the last 7 days by default" 'row "モデル別" "1 1 1 1 0 main claude-a"'
run --days 30 "$d"
it "--days widens the period" 'row "モデル別" "6 6 6 6 0 main claude-a"'
asst m3 q3 claude-a "$(usage 1000 0 0 1234567)" '[]' 2026-12-21T15:30:00Z > "$d/s.jsonl"
all "$d"
it "groups days in the local time zone, not in UTC" 'row "日別" "1,000 0 0 1,234,567 main 2026-12-22"'

group "ツールと読み直し"
d=$(tmpdir)
read_a='{"file_path":"/Users/someone/dev/app/a.ts"}'
{
  asst m1 q1 claude-a "$(usage 1 1 1 1)" "$(call t1 Read "$read_a")"
  result t1 '"12345"'
  result t1 '"12345"'
  asst m2 q2 claude-a "$(usage 1 1 1 1)" "$(call t2 Read "$read_a")"
  result t2 '[{"type":"text","text":"abc"},{"type":"image","source":{"data":"AAAAAAAAAAAA"}},{"type":"text","text":"de"}]'
  asst m3 q3 claude-a "$(usage 1 1 1 1)" "$(call t3 Read '{"file_path":"/Users/someone/once.md"}')"
  asst m4 q4 claude-a "$(usage 1 1 1 1)" "$(call t4 Read "$read_a")" 2026-12-20T03:00:00Z true
  asst m5 q5 claude-a "$(usage 1 1 1 1)" "$(call t5 Read '{"file_path":"/private/tmp/claude-501/-Users-someone-dev-app/n.txt"}')"
  asst m6 q6 claude-a "$(usage 1 1 1 1)" "$(call t6 Read '{"file_path":"/private/tmp/claude-501/-Users-someone-dev-app/n.txt"}')"
  asst m7 q7 claude-a "$(usage 1 1 1 1)" "$(call t7 Read '{"file_path":"/home/other/k.txt"}')"
  asst m8 q8 claude-a "$(usage 1 1 1 1)" "$(call t8 Read '{"file_path":"/home/other/k.txt"}')"
} > "$d/s.jsonl"
all "$d"
it "adds up calls per tool for main and sub, and the characters of the text in the results, once per call" 'row "ツール別" "7 1 8 10 Read"'
it "lists files read two or more times with main and sub counts" 'row "何度も読まれたファイル" "2 1 3 ~/dev/app/a.ts"'
it "leaves out a file read only once" '! section "何度も読まれたファイル" | grep -q once.md'
it "replaces the home directory with ~ also in the encoded form used in temporary folder names, and in the home of another user" \
  '! grep -q "someone" <<<"$out" && row "何度も読まれたファイル" "2 0 2 ~/k.txt" && section "何度も読まれたファイル" | grep -q "claude-501/~-dev-app/n.txt"'
: > "$d/s.jsonl"
for i in 01 02 03 04 05 06 07 08 09 10 11 12; do
  for n in 1 2; do asst "m$i$n" q claude-a "$(usage 1 1 1 1)" "$(call "t$i$n" Read "{\"file_path\":\"/f/$i\"}")" >> "$d/s.jsonl"; done
done
all "$d"
it "lists at most 10 files" '[ "$(section "何度も読まれたファイル" | grep -c "/f/")" = 10 ]'

d=$(tmpdir)
for n in 1 2; do asst "m$n" q claude-a "$(usage 1 1 1 1)" "$(call "t$n" Read '{"file_path":"/w/x-Users-someonelse/f"}')" >> "$d/s.jsonl"; done
all "$d"
it "replaces the encoded home only where a whole name ends, not inside a longer name" 'row "何度も読まれたファイル" "2 0 2 /w/x-Users-someonelse/f"'

group "Bash の内訳"
d=$(tmpdir)
i=0
ran() {
  i=$((i + 1))
  asst "b$i" q claude-a "$(usage 1 1 1 1)" "$(call "c$i" Bash "$(line --arg c "$1" '{command:$c}')")" 2026-12-20T03:00:00Z "${3:-false}"
  result "c$i" "$(line --arg t "$2" '$t')"
}
{
  ran "npm test -- --token SECRET" 12345
  ran "cd /SECRET/dir && CI=1 npm test" 123
  ran "/usr/bin/git diff SECRET" 1234567890 true
  ran "./scripts/run.sh SECRET" 1
  ran 'KEY="SECRET value" deploy' 12
  ran '$(cat SECRET)' 12
  ran "git --git-dir=SECRET status" 1
} > "$d/s.jsonl"
all "$d"
it "adds up Bash results per program, so it shows which output is worth shrinking" 'row "Bash の内訳" "2 0 2 8 npm test"'
it "splits main and sub, and drops the folder of a program" 'row "Bash の内訳" "0 1 1 10 git diff" && row "Bash の内訳" "1 0 1 1 run.sh"'
it "prints only the program, and a subcommand only when it is a plain word, never the arguments" \
  'row "Bash の内訳" "1 0 1 1 git" && ! grep -q SECRET <<<"$out"'
it "groups a command whose program cannot be read safely as unknown" 'row "Bash の内訳" "2 0 2 4 (不明)"'
{ ran 'cd "/SECRET; SECRET2 plan" && ls' 1; ran "cd '/SECRET && x' && ls" 1; ran 'cd /a\ SECRET && ls' 1; ran 'sk-ant-api03-SECRET' 1; ran 'ghp_SECRET' 1; } > "$d/s.jsonl"
all "$d"
it "reads past a quoted folder with separators in it, and shows neither a folder nor a key typed as a command" \
  '! grep -q SECRET <<<"$out" && row "Bash の内訳" "2 0 2 2 ls" && row "Bash の内訳" "2 0 2 2 (不明)" && row "Bash の内訳" "1 0 1 1 cd"'
keys="glpat-SECRETabc hf_SECRETabc npm_SECRETabc sk_live_SECRETabc ASIASECRET eyJSECRET.abc aSECRETb4c5d6e7f8g9"
for k in $keys; do ran "$k" 1; done > "$d/s.jsonl"; ran "git mysecretword" 1 >> "$d/s.jsonl"; ran "bash scripts/run-tests-2024-12.sh" 1 >> "$d/s.jsonl"; ran "scripts/run-tests-2024-12.sh" 1 >> "$d/s.jsonl"
all "$d"
it "hides a word shaped like a key, whatever service it belongs to, but not a script with digits in its name" \
  '! grep -q SECRET <<<"$out" && row "Bash の内訳" "7 0 7 7 (不明)" && row "Bash の内訳" "1 0 1 1 run-tests-2024-12.sh"'
it "shows only known subcommands, so a word pasted after git is not printed" \
  '! grep -q mysecretword <<<"$out" && row "Bash の内訳" "1 0 1 1 git"'
it "does not mix programs into the list of files" '! section "何度も読まれたファイル" | grep -q "npm"'
asst b0 q claude-a "$(usage 1 1 1 1)" "$(awk 'BEGIN{print "cat > f <<X"; for(i=0;i<60000;i++) print "word " i}' | jq -Rsc '[{type:"tool_use",id:"c0",name:"Bash",input:{command:.}}]' > "$d/big"; echo '[]')" > "$d/s.jsonl"
jq -c --slurpfile b "$d/big" '.message.content = $b[0]' "$d/s.jsonl" > "$d/t" && mv "$d/t" "$d/s.jsonl"; rm "$d/big"
started=$SECONDS; all "$d"
it "reads a long heredoc in seconds, because only the first words are split" '[ $((SECONDS - started)) -lt 10 ] && row "Bash の内訳" "1 0 1 0 cat"'
for n in $(seq 1 16); do ran "tool$n" "$(printf "%${n}s" x)"; done > "$d/s.jsonl"
all "$d"
it "lists the 15 programs with the most output, largest first" \
  '[ "$(section "Bash の内訳" | awk "/tool/{print \$5}" | tr "\n" " ")" = "$(seq 16 -1 2 | sed "s/^/tool/" | tr "\n" " ")" ]'

group "hook などで足された文脈"
d=$(tmpdir)
asst m1 q1 claude-a "$(usage 1 1 1 1)" > "$d/s.jsonl"
all "$d"
it "says so when the records hold no added context" 'section "足された文脈" | grep -q "記録からは取れませんでした"'
{
  hook h1 '{"type":"hook_additional_context","hookName":"SessionStart:startup","hookEvent":"SessionStart","content":["abcd","ef"]}'
  hook h1 '{"type":"hook_additional_context","hookName":"SessionStart:startup","hookEvent":"SessionStart","content":["abcd","ef"]}'
  hook h2 '{"type":"hook_success","hookName":"UserPromptSubmit","hookEvent":"UserPromptSubmit","content":"123","command":"secret-cmd"}'
  hook h3 '{"type":"hook_success","hookName":"PostToolUse:Edit","hookEvent":"PostToolUse","content":"not added to context"}'
  hook h4 '{"type":"nested_memory","path":"/Users/someone/x/CLAUDE.md","content":{"path":"/Users/someone/x/CLAUDE.md","content":"1234567"}}'
} >> "$d/s.jsonl"
all "$d"
it "adds up hook_additional_context per hook name, once per record uuid" 'row "足された文脈" "1 6 main SessionStart:startup"'
it "counts hook_success output only for SessionStart and UserPromptSubmit, the events whose output reaches the context" \
  'row "足された文脈" "1 3 main UserPromptSubmit" && ! section "足された文脈" | grep -q PostToolUse'
it "counts instruction files loaded on the way as nested_memory" 'row "足された文脈" "1 7 main nested_memory"'

group "出さないもの"
d=$(tmpdir)
{
  line '{type:"user",timestamp:"2026-12-20T03:00:00Z",message:{role:"user",content:"SECRET-PROMPT"}}'
  asst m1 q1 claude-a "$(usage 1 1 1 1)" '[{"type":"text","text":"SECRET-REPLY"},{"type":"thinking","thinking":"SECRET-THINK"}]'
  asst m2 q2 claude-a "$(usage 1 1 1 1)" "$(call t1 Bash '{"command":"curl -H SECRET-TOKEN"}')"
  asst m3 q3 claude-a "$(usage 1 1 1 1)" "$(call t2 Grep '{"pattern":"SECRET-PATTERN","path":"/a"}')"
  asst m4 q4 claude-a "$(usage 1 1 1 1)" "$(call t3 'curl SECRET-NAME' '{}')"
  result t1 '"SECRET-RESULT"'
  hook h1 '{"type":"hook_additional_context","hookName":"SessionStart","content":["SECRET-HOOK"]}'
} > "$d/s.jsonl"
all "$d"
it "never prints message text, command arguments, search patterns, tool results, hook output, or a tool name that is not a plain identifier" \
  '[ "$code" = 0 ] && ! grep -q SECRET <<<"$out" && ! grep -q SECRET "$tmp/err"'

group "壊れた行と知らない形"
d=$(tmpdir)
{
  echo '{"type":"assistant","message":'
  echo 'SECRET not json'
  echo '[1,2]'
  echo '{"no":"type"}'
  echo '{"type":"assistant","timestamp":"2026-12-20T03:00:00Z","message":"SECRET"}'
  echo '{"type":"assistant","timestamp":"SECRET","message":{"usage":{"input_tokens":1}}}'
  echo '{"type":"assistant","timestamp":"2026-12-20T03:00:00Z","message":{"usage":{"input_tokens":"SECRET"}}}'
  echo '{"type":"brand-new-kind","timestamp":"2026-12-20T03:00:00Z"}'
  echo '{"type":"system","timestamp":"2026-12-20T03:00:00Z"}'
  echo ''
  asst m1 q1 claude-a "$(usage 1 1 1 1)"
  printf '{"type":"assis'
} > "$d/s.jsonl"
all "$d"
it "skips broken lines and lines of an unexpected shape, and prints how many" '[ "$code" = 0 ] && grep -qx "飛ばした行（壊れている・形が違う）: 8" <<<"$out"'
it "counts lines of an unknown type apart, and does not count blank lines or known types without usage" 'grep -qx "知らない種類の行: 1" <<<"$out"'
it "goes on with the good lines after broken ones" 'row "モデル別" "1 1 1 1 0 main claude-a"'
it "does not echo the content of a skipped line" '! grep -q SECRET <<<"$out" && ! grep -q SECRET "$tmp/err"'
asst m1 q1 '<synthetic>' "$(usage 0 0 0 0)" > "$d/s.jsonl"
all "$d"
it "leaves out the synthetic model, which is not an API response" '[ "$code" = 0 ] && ! grep -q synthetic <<<"$out"'

group "読み取りだけ、持ち運び"
d=$(tmpdir); mkdir "$d/dir with space"
asst m1 q1 claude-a "$(usage 1 1 1 1)" > "$d/dir with space/a b.jsonl"
before=$(cd "$d" && ls -laR . && cat "dir with space/a b.jsonl")
: > "$tmp/err"; rm -f "$tmp/err"
all "$d"
it "handles spaces in paths" 'row "モデル別" "1 1 1 1 0 main claude-a"'
it "changes nothing under the record directory" '[ "$before" = "$(cd "$d" && ls -laR . && cat "dir with space/a b.jsonl")" ]'
it "leaves no temporary file behind" '[ -z "$(find "$tmp" -type f ! -name err)" ]'
it "never loads a whole file into jq at once" '! grep -qE -- "--slurp|jq +-[a-zA-Z]*s|--slurpfile|\[ *inputs" "$script"'
it "uses no GNU-only or bash 4 features, so it runs on the bash 3.2 and BSD tools of macOS" \
  '! grep -qE "date +-d|stat +-c|-printf|readlink +-f|declare +-A|mapfile|readarray|\\$\{[A-Za-z_]+(,,|\^\^)|gensub|asorti|sort +-[a-zA-Z]*V" "$script"'

finish
