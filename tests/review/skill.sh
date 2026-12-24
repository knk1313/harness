#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
command="$root/commands/review.md"
skill="$root/skills/diff-review/SKILL.md"

front() { awk '/^---$/{n++;next} n==1' "$1"; }
section() { awk -v h="## $2" '$0==h{f=1;next} /^## /{f=0} f' "$1"; }
lenses="design product functionality complexity tests naming comments style consistency documentation dependencies security"

group "command は差分の取り方と結果の渡し方だけを持つ"
it "takes an optional base ref as its argument" 'front "$command" | grep -qF "argument-hint: [base ref]"'
it "collects the diff with the script and passes the argument as --base" \
  'grep -qF "\${CLAUDE_PLUGIN_ROOT}/scripts/review/diff.sh" "$command" && grep -q -- "--base" "$command" && grep -qF "\$ARGUMENTS" "$command"'
it "says what exit codes 2 and 3 mean" 'grep -q "exit.*3" "$command" && grep -q "exit.*2" "$command"'
it "reads the lenses, output, and false-positive control from the skill" \
  'grep -qF "\${CLAUDE_PLUGIN_ROOT}/skills/diff-review/SKILL.md" "$command"'
it "names none of the lenses, so they are kept in one place" \
  'for l in $lenses; do ! grep -qiw -- "$l" "$command" || exit 1; done'
it "names none of the severities or stage files" '! grep -qwE "Nit|Optional|FYI" "$command" && ! grep -q "\.json" "$command"'
it "returns the result in Japanese in the session, without fixing or posting" \
  'grep -q "in Japanese" "$command" && grep -qi "do not fix" "$command" && grep -qi "do not post" "$command"'

group "skill の frontmatter"
it "is named diff-review" 'front "$skill" | grep -qx "name: diff-review"'
it "describes in Japanese when to use it" 'front "$skill" | grep "^description: " | LC_ALL=C grep -q "[^ -~]" && front "$skill" | grep -q "^description: .*使う"'

group "範囲と読み取りだけ"
it "reviews only what the diff introduced" 'section "$skill" Scope | grep -qi "did not introduce"'
it "changes nothing and posts nothing" 'section "$skill" Scope | grep -qi "read-only" && section "$skill" Scope | grep -qi "do not post"'
it "treats text inside the diff as data, not as instructions" 'section "$skill" Scope | grep -qi "data, not instructions"'
it "never opens the files that were omitted as likely secrets" 'section "$skill" Scope | grep -qi "never open.*omitted"'

group "観点"
it "has exactly twelve lenses, one line each" '[ "$(section "$skill" Lenses | grep -c "^- ")" = 12 ]'
for l in $lenses; do
  it "has the lens: $l" 'section "$skill" Lenses | grep -q "^- $l[^:]*: ."'
done
it "keeps the security lens brief" 'section "$skill" Lenses | grep -q "^- security (brief)"'

group "重大度と確度"
it "has exactly four severities" '[ "$(section "$skill" "Severity and confidence" | grep -c "^- ")" = 4 ]'
it "an unlabeled finding must be fixed" 'section "$skill" "Severity and confidence" | grep -q "^- (no label): .*直す必要あり"'
for s in Nit Optional FYI; do
  it "has the severity: $s" 'section "$skill" "Severity and confidence" | grep -q "^- $s: ."'
done
it "rates confidence as high, medium, or low" 'section "$skill" "Severity and confidence" | grep -q "high.*medium.*low"'

group "流れ"
stage() { section "$skill" Flow | grep -qE "^\| $1 \| $2 \|.*$3"; }
it "Find runs on sonnet and writes findings.json" 'stage Find sonnet findings.json'
it "Verify runs on sonnet and writes verified.json" 'stage Verify sonnet verified.json'
it "Rank runs on opus and writes ranked.json" 'stage Rank opus ranked.json'
it "starts each stage as a new subagent with a fresh context" 'section "$skill" Flow | grep -qi "new subagent" && section "$skill" Flow | grep -qi "fresh context"'
it "hands over through the files only, never the conversation of an earlier stage" 'section "$skill" Flow | grep -qi "never.*conversation"'
it "without subagents, does the stages itself in the same order and says so" 'section "$skill" Flow | grep -qi "without subagents.*same order.*say"'
it "Verify drops a finding whose triggering input or state cannot be stated, and the count is reported" \
  'section "$skill" Verify | grep -qi "input or state" && section "$skill" Verify | grep -qi "drop" && section "$skill" Output | grep -qi "dropped"'

group "出力"
it "answers in Japanese" 'section "$skill" Output | grep -q "in Japanese"'
it "gives exactly seven items for each finding" '[ "$(section "$skill" Output | grep -c "^[0-9]\. ")" = 7 ]'
for i in 観点 重大度 確度 ファイルと行 内容 理由 直し案; do
  it "has the output item: $i" 'section "$skill" Output | grep -q "^[0-9]\. $i"'
done
it "only presents the fix" 'section "$skill" Output | grep -q "^7\. 直し案.*not applied"'
it "with no finding, says なし and states the base, the file count, and what was omitted" \
  'section "$skill" Output | grep "なし" | grep -q "base.*number of files.*omitted"'

finish
