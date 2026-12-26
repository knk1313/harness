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
it "keeps the security lens brief, and puts how to look in its own section" \
  'section "$skill" Lenses | grep -q "^- security (brief).*Security section"'

group "セキュリティ"
it "looks first at what the removed lines guaranteed" 'section "$skill" Security | grep -qi "removed lines first.*guarantee"'
it "compares new code with its siblings, because no line of a missing check looks wrong" \
  'section "$skill" Security | grep -qi "sibling" && section "$skill" Security | grep -qi "missing"'
it "looks at whether a failed check denies" 'section "$skill" Security | grep -qi "error.*deny"'
it "reports only with an attacker, an input or data, a path, a control, and a gain, so that hardening advice stays out" '
  for w in "who" "path" "control" "gains"; do section "$skill" Security | grep "^Report" | grep -qi "$w" || exit 1; done'
it "accepts a control that sits elsewhere on the path" 'section "$skill" Security | grep -qi "control elsewhere on the path"'
it "reads the threat model from the folder, never from the working tree" \
  'section "$skill" Security | grep -q "threat-model.md" && section "$skill" Security | grep -q "not .docs/THREAT_MODEL.md. in the working tree"'
it "drops what the threat model accepts, except a serious hole, which names the entry it goes against" \
  'section "$skill" Security | grep -qi "accepted.*drop" && section "$skill" Security | grep -qi "serious.*name the entry"'
it "lets the user confirm when the diff touches the threat model, also when the base has none" 'section "$skill" Security | grep -q "^When the diff adds, edits, or deletes .docs/THREAT_MODEL.md.*FYI"'
it "does the review without a threat model" 'section "$skill" Security | grep -qi "without one"'
for s in Find Verify; do
  it "the $s stage is given the threat model" 'section "$skill" Flow | grep "^| $s |" | grep -q "threat-model.md. if it exists"'
done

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
it "Verify sorts each finding into confirmed, unconfirmed, or dropped" \
  'for k in Confirmed Unconfirmed Dropped; do section "$skill" Verify | grep -q "^- $k: ." || exit 1; done'
it "Verify keeps a finding apart, instead of dropping it, when the code that decides cannot be read" \
  'section "$skill" Verify | grep "^- Unconfirmed" | grep -qi "cannot read.*name"'
it "asks for both paths of a rename, because the changed files list both" 'section "$skill" Find | grep -q "rename.*both paths"'
it "a second Find adds to the results of the first, instead of replacing them" \
  'section "$skill" Flow | grep -qi "give it the printed list" && section "$skill" Find | grep -qi "given a list.*keep what.*already hold"'
it "Verify also drops what the threat model rules out" 'section "$skill" Verify | grep "^- Dropped" | grep -q "threat model rules it out"'
it "keeps a finding of medium confidence among the confirmed ones unless the deciding step cannot be read" \
  'section "$skill" Verify | grep "^- Confirmed" | grep -q "medium"'
it "Verify confirms a missing check from the siblings, instead of leaving it open because a wrapper is not in the repository" \
  'section "$skill" Verify | grep "^- Unconfirmed" | grep -qi "siblings.*enough"'
it "gives a line of the new version to a finding about a line that is gone" 'section "$skill" Find | grep -qi "removed.*where it should be"'
it "Verify gives the line that shows a dropped finding is wrong, so that the user can check the check" \
  'section "$skill" Verify | grep "^- Dropped" | grep -qi "path:line"'
it "Find lists the files it read to the end, and the script compares them with the changed files" \
  'section "$skill" Find | grep -q "reviewed.txt.*to the end" && section "$skill" Flow | grep -qF "\${CLAUDE_PLUGIN_ROOT}/scripts/review/coverage.sh"'
it "gives files that were not read to one more Find, then reports what is left as an incomplete review" \
  'section "$skill" Flow | grep -qi "exit 4.*once" && section "$skill" Output | grep -q "^With files left unread.*未完了"'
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

it "never writes なし alone when files were left unread" 'section "$skill" Output | grep "なし" | grep -q "every file was read"'
it "still shows unconfirmed findings under なし" 'section "$skill" Output | grep "なし" | grep -q "any unconfirmed"'
it "states the assumed attacker in the output when there is no threat model" 'section "$skill" Output | grep -q "no threat model.*attacker"'
it "shows unconfirmed findings apart from the findings, with what would decide them" \
  'section "$skill" Output | grep "確認できなかった指摘" | grep -qi "decide"'
it "shows each dropped finding in one line with its reason" 'section "$skill" Output | grep -qi "dropped.*one line each.*reason"'

finish
