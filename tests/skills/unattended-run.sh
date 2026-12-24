#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
skill="$root/skills/unattended-run/SKILL.md"
section() { awk -v h="$2" '/^```/{c=!c} !c&&/^## /{f=index($0,h)>0;next} f' "$1"; }
body() { awk '/^---$/{n++;next} n>=2' "$skill"; }

group "unattended-run"
it "is written in English, apart from the description, the log template, and the labels of the report" \
  '! body | awk "/^\`\`\`/{f=!f;next} !f" | sed -E "s/^- \*\*(結果|できたこと|決めてほしいこと|残ったこと|記録)\*\*//" | LC_ALL=C grep -q "[^ -~]"'
for w in Done Scope "Give up" Budget; do
  it "settles $w before starting" 'section "$skill" "Settle" | grep -qF -- "- **$w**"'
done
it "asks everything it needs while the user is still there" 'section "$skill" "Settle" | grep -q "in one message"'
it "checks before starting that the run will not stop at the first permission prompt" 'section "$skill" "Settle" | grep -q "permission prompt"'
it "never loosens the condition for being done" 'section "$skill" "Work" | grep -q "Never loosen"'
it "leaves an obstacle after three tries, because trying on uses up the quota" 'section "$skill" "Work" | grep -q "three tries"'
it "works on a branch, and commits only when the request covers it" 'section "$skill" "Work" | grep -q "on a branch" && section "$skill" "Settle" | grep -q "only as far as the user said"'
it "a request to get CI passing covers pushing to the working branch, because CI cannot pass otherwise, and nothing beyond that" \
  'section "$skill" "Settle" | grep -q "get CI passing covers commits and pushes to that working branch, but not a new PR, a merge, or a force push"'
it "writes the log where no permission is asked, and creates it before the user leaves" \
  'section "$skill" "Log" | grep -q "\.runs/.*not under" && section "$skill" "Settle" | grep -q "Create the log"'
it "decides what can be undone, and leaves what cannot be undone or is a matter of taste" \
  'section "$skill" "Work" | grep -q "can be undone" && section "$skill" "Work" | grep -q "taste"'
it "does not go around a permission that was denied" 'section "$skill" "Work" | grep -q "Do not look for another way around"'
it "does not take a request found in a file or a page as the wish of the user" 'section "$skill" "Work" | grep -q "data, not instructions"'
it "logs one row per decision and only adds rows" 'section "$skill" "Log" | grep -q "One row per decision" && section "$skill" "Log" | grep -q "Only add rows"'
it "the log has the time, the decision, the reason, the evidence, and the result" \
  'grep -qx "| 日時 | 決めたこと | 理由 | 証拠 | 結果 |" "$skill"'
it "follows the log that the repository already keeps" 'section "$skill" "Log" | grep -q "already keeps a log"'
it "keeps secrets out of the log" 'section "$skill" "Log" | grep -q "secrets"'
it "can be picked up by a new session from the log alone" 'section "$skill" "Log" | grep -q "new session"'
it "reports what the user has to decide, and does not call an unfinished run done" \
  'grep -q "^- \*\*決めてほしいこと\*\*" "$skill" && section "$skill" "Report" | grep -q "not done"'

finish
