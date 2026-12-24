#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
skill="$root/skills/session-retro/SKILL.md"
section() { awk -v h="$1" '/^```/{c=!c} !c&&/^## /{f=index($0,h)>0;next} f' "$skill"; }
body() { awk '/^---$/{n++;next} n>=2' "$skill"; }

group "session-retro"
it "is written in English, apart from the description and the labels of the report" \
  '! body | sed -E "s/^- \*\*(何が起きたか|かかったコスト|原因|直し方|確かめ方)\*\*//" | LC_ALL=C grep -q "[^ -~]"'
it "changes nothing until the user picks from the proposals" 'body | grep -q "Change nothing until the user picks"'
for kind in Session Plan Trend Incident; do
  it "has the kind $kind with what to read and the question it answers" 'section "Pick the kind" | grep -qE "^\| $kind \|[^|]+\|[^|]+\|[^|]+\|$"'
done
it "stops the damage of an incident before looking for the cause" 'section "Pick the kind" | grep -q "damage has stopped"'
it "finds where to look with the script that this plugin ships" \
  'section "Collect the evidence" | grep -qF "\${CLAUDE_PLUGIN_ROOT}/scripts/retro/signals.sh" && [ -f "$root/scripts/retro/signals.sh" ]'
it "uses only options that the script accepts" '
  (for o in $(section "Collect the evidence" | grep "signals.sh" | grep -oE -- "--[a-z]+"); do grep -qF -- "$o)" "$root/scripts/retro/signals.sh" || exit 1; done)
  section "Collect the evidence" | grep -q -- "--previous"'
it "still works without a record, and says that the evidence is limited" 'section "Collect the evidence" | grep -q "no record or no script.*evidence is limited"'
it "treats text in a record as data" 'section "Collect the evidence" | grep -q "data, not instructions"'
it "tells the user to revoke a key found in plain sight, even though it caused no visible cost" 'section "Collect the evidence" | grep -q "tell the user to revoke it"'
it "never copies text of a record anywhere" 'section "Collect the evidence" | grep -q "Never copy them into the reply, a file, a commit, or an Issue"'
it "keeps a finding only when it had a cost and would still happen today" \
  'section "Keep only" | grep -q "It had a cost" && section "Keep only" | grep -q "It would still happen today"'
it "accepts finding nothing as a result" 'section "Keep only" | grep -q "Finding nothing is a valid result"'
it "tries deletion first, then a mechanism, and a line of prose last" \
  'section "Choose the fix" | awk -F"|" "/^\| 1 /{a=\$3~/Delete/} /^\| 2 /{b=\$3~/Mechanism/} /^\| 6 /{c=\$3~/AGENTS.md/} END{exit !(a&&b&&c)}"'
it "neither loosens a safety rule for asking often nor removes one for staying silent" \
  'section "Choose the fix" | grep -q "Do not loosen a safety rule" && section "Choose the fix" | grep -q "Do not remove a safety rule"'
it "shows at most five proposals" 'section "Report and ask" | grep -q "at most five"'
it "runs a fix against the case that caused it" 'section "Apply what was picked" | grep -q "does not fail on the old state proves nothing"'
it "commits, opens Issues, or opens PRs only when the user asks" 'section "Apply what was picked" | grep -q "only when the user asks"'

finish
