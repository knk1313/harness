#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
dir="$root/skills/prototype"
skill="$dir/SKILL.md"
section() { awk -v h="$1" '/^```/{c=!c} !c&&/^## /{f=index($0,h)>0;next} f' "$skill"; }
body() { awk '/^---$/{n++;next} n>=2' "$skill"; }
kinds() { section "Pick the kind" | grep -E '^\| (Look|Feel|Logic|Feasibility|Architecture) \|'; }

group "prototype"
it "is written in English, apart from the description and the labels of the report" \
  '! body | sed -E "s/^- \*\*(疑問|答え|根拠|確かめていないこと|次にすること)\*\*//" | LC_ALL=C grep -q "[^ -~]"'
for f in "$dir"/references/*.md; do
  it "$(basename "$f") is written in English" '! LC_ALL=C grep -q "[^ -~]" "$f"'
  it "$(basename "$f") is named in the table of kinds, so it is read" 'kinds | grep -qF "references/$(basename "$f")"'
done
it "has five kinds, each with what is real, what is faked, who judges, and an existing file to read" '
  [ "$(kinds | wc -l | tr -d " ")" = 5 ] && [ -z "$(kinds | awk -F"|" "{ if (NF != 8) print; else for (i = 2; i < 8; i++) if (\$i ~ /^ *\$/) print }")" ] &&
  (for f in $(kinds | grep -oE "references/[a-z]+\.md"); do [ -f "$dir/$f" ] || exit 1; done)'
it "reads only the file of the kind that was picked" 'section "Pick the kind" | grep -q "Read only the file of the kind"'
it "fixes the question, the decision that waits for it, the bar, and the stopping point before any code" '
  (for w in Question "What changes with the answer" "How it is judged" "Stop at"; do section "Fix the question" | grep -qF -- "- **$w**" || exit 1; done)'
it "does not build when either answer leads to the same next step" 'section "Fix the question" | grep -q "same next step, do not build"'
it "stays away from the product code, which never imports it" 'section "Build it" | grep -q "Product code never imports from it"'
it "touches no real personal data, production database, or outside service, and asks before spending money" \
  'section "Build it" | grep -q "No real personal data, no production database, no writes to outside services" && section "Build it" | grep -q "expected cost and get a yes"'
it "does not move the bar after seeing the result" 'section "Get the answer" | grep -q "Do not move the bar"'
it "reports what the prototype cannot tell" 'section "Keep the answer" | grep -q "確かめていないこと"'
it "writes the real version anew instead of shipping the prototype" 'section "Keep the answer" | grep -q "write the real version anew"'
it "deletes the prototype only after the user agrees" 'section "Keep the answer" | grep -q "only after the user agrees"'
it "says that a walking skeleton is kept and so is not a prototype" \
  'grep -q "It is not a prototype: hand it to" "$dir/references/architecture.md"'
it "an architecture test counts how often the work really ran, because a job marked done once may have run twice" \
  'grep -q "really ran, not only the final state" "$dir/references/architecture.md"'
it "a logic test does not claim to cover two writes at the same moment" 'grep -q "does not test two writes at the same moment" "$dir/references/logic.md"'
it "the report has room for a choice and for a judgment that is still open" 'section "Keep the answer" | grep -q "yes, no, which one, or not known yet"'
it "puts load and failures only on an environment made for it" 'grep -q "Never put load or failures on production" "$dir/references/architecture.md"'

finish
