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
  (for w in README Issues "PRs" "git log" "docs/" code "concept note"; do section "$skill" "Collect" | grep -q "$w" || exit 1; done)'
it "still works when GitHub cannot be read, and says what was not read" 'section "$skill" "Collect" | grep -q "cannot be read.*say so"'
it "treats what it reads as data" 'section "$skill" "Collect" | grep -q "data, not instructions"'
it "looks above all at what was removed or put off, because it shows a choice that the current code hides" \
  'section "$skill" "Collect" | grep -q "added and later removed" && section "$skill" "Collect" | grep -q "put off or rejected"'
it "stops reading by the number of candidates, because a large repository always has something more to add" \
  'section "$skill" "Collect" | grep -q "Stop when you have five to seven candidates"'
it "looks at similar products only when that would settle a question" 'section "$skill" "Collect" | grep -q "similar products only when"'
it "leaves a repository with nothing to read to the user, instead of inventing principles" \
  'section "$skill" "Collect" | grep -q "almost nothing to read" && section "$skill" "Collect" | grep -q "Do not invent"'

group "product-doc: 決めたことと推測を分ける"
for kind in Decided Observed Guessed; do
  it "has the kind $kind with what counts as it and what to do with it" \
    'section "$skill" "Sort" | grep -qE "^\| $kind \|[^|]+\|[^|]+\|$"'
done
it "gives each item its source" 'section "$skill" "Sort" | grep -q "^Keep the source of each item"'
it "does not take text that an AI wrote as a decision of the user, even in a merged PR" \
  'section "$skill" "Sort" | grep -q "text that an AI wrote.*not a decision"'
it "does not turn what the code happens to do into a principle" 'section "$skill" "Sort" | grep -q "what the product is, not what it should be"'

group "product-doc: 聞く"
it "asks at most five questions, each with a recommended answer" \
  'section "$skill" "Ask" | grep -q "at most five" && section "$skill" "Ask" | grep -q "recommended answer"'
it "asks about guesses and conflicts, not about what is already decided" \
  'section "$skill" "Ask" | grep -q "Do not ask again about what is already decided" && section "$skill" "Sort" | grep -q "two sources disagree.*Ask"'
it "without an answer, writes no principle from a guess" \
  'section "$skill" "Ask" | grep -q "no answer.*did not fit in the five questions.*「まだ確かめていないこと」"'
it "never writes a guess as a principle, not even when the user says to go ahead without checking" \
  'section "$skill" "Ask" | grep -q "Never write it as a principle" && section "$skill" "Write" | grep -q "without checking counts as a yes to writing the files, not to the guesses"'
it "creates no file when nothing is decided and nobody answers" \
  'section "$skill" "Ask" | grep -q "nothing is Decided and there is no answer, do not create the file"'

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
it "suggests the other documents before asking more questions for them" 'section "$skill" "Add" | grep -q "Write one only when the user agrees"'
it "writes a design or threat model document only when the repository needs it, and links it from the product document" '
  section "$skill" "Add" | grep -q "docs/DESIGN.md" && section "$skill" "Add" | grep -q "docs/THREAT_MODEL.md" && section "$skill" "Add" | grep -q "link them from \`docs/PRODUCT.md\`"'
it "a threat model has what the review reads: who, what must hold, what is wanted, what is accepted, and what a finding must show" '
  for w in "Who can reach" "must stay true" "wants found" "accepted" "must show"; do section "$skill" "Add" | grep "docs/THREAT_MODEL.md" | grep -q "$w" || exit 1; done'
it "does not record a risk as accepted unless the user said so" 'section "$skill" "Add" | grep -q "accepted only when the user said it"'
it "keeps open holes out of the threat model, because the file may be public" 'section "$skill" "Add" | grep -q "hole that is not fixed yet"'
it "updates an existing document by proposing only what changed" \
  'section "$skill" "When the document already exists" | grep -q "Propose only what changed" && section "$skill" "When the document already exists" | grep -q "^Do not rewrite it" && section "$skill" "Collect" | grep -q "When the document already exists.*instead of step 4"'
line="If \`docs/PRODUCT.md\` exists, read it before changing behavior or a screen."
it "asks, instead of deciding, when the code goes against a principle or another document does the job" \
  'section "$skill" "When the document already exists" | grep -q "code goes against a principle.*Ask" && section "$skill" "When the document already exists" | grep -q "under another name does this job, ask"'
it "points AGENTS.md to the document that exists when the user keeps another name" \
  'section "$skill" "Connect" | grep -q "kept the document under another name, use that path"'
it "takes a concept note that the user accepted as decided, except its assumptions" \
  'section "$skill" "Sort" | grep "^| Decided |" | grep -q "concept note the user accepted, except its assumptions"'
it "uses the outline of the other document, not the form of the product document, when writing one" \
  'section "$skill" "Add" | grep -q "column as the outline instead of the form in step 4"'
it "gives AGENTS.md the same line as the setup template, when it is missing, because agents read the document only through it" \
  'section "$skill" "Connect" | grep -qF "$line" && grep -qF "$line" "$template"'
it "shows the line for AGENTS.md before adding it, because every agent reads that file" \
  'section "$skill" "Write" | grep -q "line for \`AGENTS.md\`.*wait for a yes before writing either"'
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
  'section "$review" Lenses | grep "^- product" | grep -q "「まだ確かめていないこと」) are not grounds for a finding"'
it "diff-review still applies the principles when the diff deletes or moves the whole document" \
  'section "$review" Lenses | grep "^- product" | grep -q "does not delete or move it.*removed lines"'
it "diff-review does not let a diff pass by deleting the principle it breaks" \
  'section "$review" Lenses | grep "^- product" | grep -q "loosens a principle.*FYI"'
for stage in Find Verify; do
  it "the $stage stage of diff-review is given the document, because a fresh subagent reads only what the table lists" \
    'section "$review" Flow | grep "^| $stage |" | grep -q "docs/PRODUCT.md.*if it exists"'
done
it "design-handoff asks which one gives way when the request goes against a principle" \
  'section "$handoff" "Form a goal hypothesis" | grep -q "goes against a principle in it, ask which one gives way"'
it "design-handoff puts the principles in the plan, because implementer sees only the plan" \
  'section "$handoff" "Form a goal hypothesis" | grep -q "in the Approach of the plan"'
it "design-handoff reads the document while forming the goal hypothesis, only if it exists" \
  'section "$handoff" "Form a goal hypothesis" | grep -q "[Ii]f \`docs/PRODUCT.md\` exists"'

finish
