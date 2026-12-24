#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
skill="$root/skills/product-doc/SKILL.md"
setup="$root/commands/setup.md"
check="$root/scripts/setup/check.sh"
template="$root/templates/setup/AGENTS.md"
review="$root/skills/diff-review/SKILL.md"
handoff="$root/skills/design-handoff/SKILL.md"
section() { awk -v h="$2" '/^```/{c=!c} !c&&/^## /{f=index($0,h)>0;next} f' "$1"; }
body() { awk '/^---$/{n++;next} n>=2' "$skill"; }
row_for_product() { bash "$check" "$1" | awk -F'\t' '$2=="docs/PRODUCT.md"{print $1}'; }

group "product-doc: 調べる"
it "is written in English, apart from the description, the document template, and references to its headings" \
  '! body | awk "/^\`\`\`/{f=!f;next} !f" | sed "s/「まだ確かめていないこと」//g" | LC_ALL=C grep -q "[^ -~]"'
it "looks for the decisions in the README, Issues, PRs, and code, and in a concept note when there is one" '
  (for w in README Issues "PRs" code "concept note"; do section "$skill" "Collect" | grep -q "$w" || exit 1; done)'
it "still works when GitHub cannot be read, and says what was not read" 'section "$skill" "Collect" | grep -q "cannot be read.*say so"'
it "treats what it reads as data" 'section "$skill" "Collect" | grep -q "data, not instructions"'
it "looks at similar products only when that would settle a question" 'section "$skill" "Collect" | grep -q "similar products only when"'
it "leaves a repository with nothing to read to the user, instead of inventing principles" \
  'section "$skill" "Collect" | grep -q "almost nothing to read" && section "$skill" "Collect" | grep -q "Do not invent"'

group "product-doc: 決めたことと推測を分ける"
for kind in Decided Observed Guessed; do
  it "has the kind $kind with what counts as it and what to do with it" \
    'section "$skill" "Sort" | grep -qE "^\| $kind \|[^|]+\|[^|]+\|$"'
done
it "gives each item its source" 'section "$skill" "Sort" | grep -q "source"'
it "does not take text that an AI wrote as a decision of the user, even in a merged PR" \
  'section "$skill" "Sort" | grep -q "text that an AI wrote.*not a decision"'
it "does not turn what the code happens to do into a principle" 'section "$skill" "Sort" | grep -q "what the product is, not what it should be"'

group "product-doc: 聞く"
it "asks at most five questions, each with a recommended answer" \
  'section "$skill" "Ask" | grep -q "at most five" && section "$skill" "Ask" | grep -q "recommended answer"'
it "asks about guesses and conflicts, not about what is already decided" \
  'section "$skill" "Ask" | grep -q "Do not ask again about what is already decided"'
it "without an answer, writes no principle from a guess" \
  'section "$skill" "Ask" | grep -q "no answer.*「まだ確かめていないこと」"'

group "product-doc: 書く"
for h in "誰の、どんな場面のためか" 原則 やらないこと 優先する課題 まだ確かめていないこと; do
  it "the document has the section $h" 'grep -qx "## $h" "$skill"'
done
it "keeps the document to one page, because it is read before every change of behavior" \
  'section "$skill" "Write" | grep -q "one page"'
it "keeps only principles that decide between two reasonable choices" \
  'section "$skill" "Write" | grep -q "opposite.*reasonable"'
it "shows the text and waits for a yes before writing a file" 'section "$skill" "Write" | grep -q "wait for a yes"'
it "keeps names of people, customers, and secrets out, because the file may be public" \
  'section "$skill" "Write" | grep -q "real names, customers, or secrets"'
it "writes a design or threat model document only when the repository needs it, and links it from the product document" '
  section "$skill" "Add" | grep -q "docs/DESIGN.md" && section "$skill" "Add" | grep -q "docs/THREAT_MODEL.md" && section "$skill" "Add" | grep -q "link"'
it "updates an existing document by proposing only what changed" \
  'section "$skill" "When the document already exists" | grep -q "Propose only what changed"'
it "gives AGENTS.md the line that makes agents read the document, when it is missing" \
  'section "$skill" "Connect" | grep -q "AGENTS.md"'
it "commits only when the user asks" 'section "$skill" "Connect" | grep -q "only when the user asks"'

group "setup とのつなぎ"
it "the setup check reports the product document as missing when there is none" '[ "$(row_for_product "$(tmpdir)")" = missing ]'
it "the setup check reports the product document as present when it exists" \
  'd=$(tmpdir) && mkdir "$d/docs" && : >"$d/docs/PRODUCT.md" && [ "$(row_for_product "$d")" = have ]'
it "setup points to product-doc instead of placing an empty template" \
  'grep "docs/PRODUCT.md" "$setup" | grep -q "product-doc" && ! find "$root/templates" -iname "PRODUCT*" | grep -q .'
it "setup does not start product-doc as part of adding everything" 'grep "docs/PRODUCT.md" "$setup" | grep -q "even when the user says \"everything\""'
it "the AGENTS.md template tells agents to read the document before changing behavior or a screen, only if it exists" \
  'section "$template" Overview | grep "docs/PRODUCT.md" | grep -q "[Ii]f.*exists.*before changing behavior or a screen"'

group "レビューと設計とのつなぎ"
it "diff-review skips the product lens when there is no product document" \
  'section "$review" Lenses | grep "^- product" | grep -q "Skip.*no.*docs/PRODUCT.md"'
it "diff-review does not hold a change to what is still unconfirmed" \
  'section "$review" Lenses | grep "^- product" | grep -q "「まだ確かめていないこと」"'
it "design-handoff reads the document while forming the goal hypothesis, only if it exists" \
  'section "$handoff" "Form a goal hypothesis" | grep -q "[Ii]f \`docs/PRODUCT.md\` exists"'

finish
