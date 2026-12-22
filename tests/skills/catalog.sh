#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"

front() { awk '/^---$/{n++;next} n==1' "$1"; }

group "skills/ の全スキル"
for dir in "$root"/skills/*/; do
  name=$(basename "$dir")
  skill="$dir/SKILL.md"
  it "$name has a SKILL.md whose name matches its folder" 'front "$skill" | grep -qE "^name: \"?$name\"?$"'
  it "$name has a description, so Claude can tell when to use it" 'front "$skill" | grep -qE "^description: .+"'
  for readme in README.md README.en.md; do
    it "$readme links to $name" 'grep -qF "](skills/$name/SKILL.md)" "$root/$readme"'
  done
done

group "design-handoff の前提"
it "design-handoff says to report a missing implementer agent before starting" \
  'grep -q "implementer.md.*なければ作業を始める前に" "$root/skills/design-handoff/SKILL.md"'
for readme in README.md README.en.md; do
  it "$readme names the implementer agent file that the user has to prepare" 'grep -qF "~/.claude/agents/implementer.md" "$root/$readme"'
done

finish
