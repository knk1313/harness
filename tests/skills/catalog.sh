#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"

front() { awk '/^---$/{n++;next} n==1' "$1"; }

group "skills/ の全スキル"
for dir in "$root"/skills/*/; do
  name=$(basename "$dir")
  skill="$dir/SKILL.md"
  it "$name has a SKILL.md whose name matches its folder" 'front "$skill" | grep -qE "^name: \"?$name\"?$"'
  it "$name is described in Japanese, so it reacts to requests typed in Japanese" 'front "$skill" | grep "^description: " | LC_ALL=C grep -q "[^ -~]"'
  for readme in README.md README.en.md; do
    it "$readme links to $name" 'grep -qF "](skills/$name/SKILL.md)" "$root/$readme"'
  done
done

handoff="$root/skills/design-handoff/SKILL.md"
pr="$root/skills/create-pr/SKILL.md"
section() { awk -v h="$2" '/^## /{f=index($0,h)>0;next} f' "$1"; }

group "design-handoff"
it "design-handoff is written in English, apart from the description and the stop word that implementer returns" \
  '! awk "/^---\$/{n++;next} n>=2" "$handoff" | sed "s/途中で停止//g" | LC_ALL=C grep -q "[^ -~]"'
it "design-handoff keeps the exact stop word that implementer returns" 'grep -qF "途中で停止" "$handoff"'
it "design-handoff hands off to the agent that this plugin ships" 'section "$handoff" "Hand off to implementer" | grep -q "harness:implementer"'
it "design-handoff names a fallback agent, and reports before starting when there is none" \
  'grep -q "^Prerequisite: .*harness:implementer.*If neither exists, say so before starting" "$handoff"'
it "design-handoff writes the plan in the language of the user" 'section "$handoff" "Write the plan file" | grep -q "language the user writes in"'
it "design-handoff commits or opens a PR only when the user asks" 'section "$handoff" "Review and report" | grep -q "only when the user asks"'

agent="$root/agents/implementer.md"
group "implementer エージェント"
it "implementer ships with the plugin, so design-handoff works without a file prepared by the user" '[ -f "$agent" ] && front "$agent" | grep -qx "name: implementer"'
it "implementer always runs on sonnet, which is the point of the handoff" 'front "$agent" | grep -qx "model: sonnet"'
it "implementer cannot start other agents" 'front "$agent" | grep "^tools: " | grep -qvE "Agent|Task"'
it "implementer takes only the plan path and the unit ID" 'grep -q "path of a plan file and the ID of one work unit" "$agent"'
it "implementer changes only the files that the unit lists" 'grep -q "Change only the files listed for the unit" "$agent"'
it "implementer stops instead of deciding a design question" 'grep -q "Do not decide it yourself" "$agent"'
it "implementer returns the same stop word that design-handoff waits for" 'grep -qF "途中で停止" "$agent"'
it "implementer does not commit, push, or open a PR" 'grep -q "Do not commit, push, or open a PR" "$agent"'
it "implementer reports briefly, without whole files of code" 'grep -q "Do not paste whole files" "$agent"'
for readme in README.md README.en.md; do
  it "$readme lists the implementer agent" 'grep -qF "](agents/implementer.md)" "$root/$readme"'
done

group "create-pr"
it "create-pr is described as only for an explicit request to create or update a PR" \
  'front "$pr" | grep "^description: " | grep -q "はっきり頼まれたときだけ使う"'
it "create-pr does not take being loaded as permission to commit, push, or open a PR" \
  'section "$pr" "Git-operation exception" | grep -q "being loaded is not a request" && ! grep -q "Invoking this skill is the user" "$pr"'
it "create-pr changes nothing when only the PR text is wanted" \
  'section "$pr" "Git-operation exception" | grep -q "only the PR text.*do not create a branch, stage, commit, push"'
it "create-pr uses a default form when the repository has no template, instead of stopping" \
  'section "$pr" "Build the PR body" | grep -q "no template exists.*default form" && ! grep -q "template is missing" "$pr"'
for h in Summary Changes Testing Risks; do
  it "the default form of create-pr has the heading $h" 'section "$pr" "Build the PR body" | grep -qE "^ *- \*\*$h\*\*: ."'
done
it "create-pr adds no template file to the repository and reports that it used the default form" \
  'section "$pr" "Build the PR body" | grep -q "Do not add a template file.*say in the report"'
it "create-pr still stops when it cannot tell which of several templates to use" \
  'section "$pr" "Build the PR body" | grep -q "several templates.*stop"'

finish
