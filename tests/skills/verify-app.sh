#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
skill="$root/skills/verify-app/SKILL.md"
template="$root/templates/setup/AGENTS.md"
handoff="$root/skills/design-handoff/SKILL.md"
section() { awk -v h="$2" '/^```/{c=!c} !c&&/^## /{f=index($0,h)>0;next} f' "$1"; }
body() { awk '/^---$/{n++;next} n>=2' "$skill"; }

group "verify-app"
it "is written in English, apart from the description and the document template" \
  '! body | awk "/^\`\`\`/{f=!f;next} !f" | LC_ALL=C grep -q "[^ -~]"'
it "uses what the repository already has before adding anything" 'section "$skill" "Find" | grep -q "Use what is there first"'
it "does not write a second document when one already does the job" 'section "$skill" "Find" | grep -q "do not write \`docs/verify.md\` beside it"'
for h in 起動 使える状態の見分け方 操作 証拠 片付け 確かめる機能; do
  it "the document has the section $h" 'grep -qx "## $h" "$skill"'
done
it "runs the steps once before handing the document over" 'section "$skill" "Write" | grep -q "Run the whole document once"'
it "keeps the document in docs/, so agents other than Claude Code read it too" 'section "$skill" "Write" | grep -q "docs/verify.md"'
it "drives the path a user takes, not an internal shortcut" 'section "$skill" "Check" | grep -q "the way a user reaches it"'
it "checks the state before and after, and the side effects, not only the last screen" 'section "$skill" "Check" | grep -q "before and after" && section "$skill" "Check" | grep -q "side effects"'
it "also tries one case next to the change that must not have changed" 'section "$skill" "Check" | grep -q "must not have changed"'
it "touches no production data and no outside service" 'section "$skill" "Check" | grep -q "No production data"'
it "stops only what it started, and keeps the evidence" 'section "$skill" "Check" | grep -q "Stop only what you started" && section "$skill" "Check" | grep -q "keep the evidence"'
it "looks at a screenshot before calling it evidence, because a blank one also saves without an error" 'section "$skill" "Check" | grep -q "Open every screenshot"'
it "does not count a passing build or an unclear result as verified" 'section "$skill" "Report" | grep -q "does not count" && section "$skill" "Report" | grep -q "unclear"'
it "reports a problem found on the way apart from the result, so that it is not lost under works" 'section "$skill" "Report" | grep -q "^- \*\*Found\*\*"'
it "adds no test tool to the dependencies of the project" 'section "$skill" "Find" | grep -q "do not add one to its dependencies"'
it "reports what was not checked" 'section "$skill" "Report" | grep -q "Not checked"'
it "asks the user only for what an agent cannot operate, with exact steps" 'section "$skill" "Report" | grep -q "exact steps"'
it "fixes nothing it finds unless that was the task" 'section "$skill" "Report" | grep -q "Do not fix"'
it "does not commit evidence, because a picture can show private data" 'section "$skill" "Report" | grep -q "Do not commit the evidence"'

group "つなぎ"
line="If \`docs/verify.md\` exists, check the features your change touches with it, once, when the whole change is finished."
it "the AGENTS.md template and the skill use the same line, which asks for the touched features once and not for everything each time" \
  'section "$template" "Verify before finishing" | grep -qF "$line" && section "$skill" "Write" | grep -qF "$line"'
it "design-handoff checks the app once in the parent, because parallel units would compete for it" \
  'section "$handoff" "Review and report" | grep -q "docs/verify.md.*once for the whole change"'
it "adds no document when the user only wanted a change checked" 'section "$skill" "Find" | grep -q "check first (step 3) and offer"'
it "does not report an app that the sandbox hides as broken, and does not change the settings" \
  'section "$skill" "Find" | grep -q "not checked because of the sandbox.*Do not change the settings yourself"'
it "design-handoff takes the check from the document, only if it exists" \
  'section "$handoff" "Decide the finished state first" | grep -q "If \`docs/verify.md\` exists"'

finish
