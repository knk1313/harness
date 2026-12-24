#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
skill="$root/skills/bug-fix/SKILL.md"
section() { awk -v h="$2" '/^```/{c=!c} !c&&/^## /{f=index($0,h)>0;next} f' "$1"; }
body() { awk '/^---$/{n++;next} n>=2' "$skill"; }

group "bug-fix"
it "is written in English, apart from the description and the labels of the report" \
  '! body | sed -E "s/^- \*\*(何が起きていたか|原因|直し方|確かめたこと|残っていること)\*\*//" | LC_ALL=C grep -q "[^ -~]"'
it "changes no product code before the bug is reproduced" 'body | grep -q "Do not change product code before you have seen the bug"'
it "reproduces on the surface where it was reported" 'section "$skill" "Reproduce" | grep -q "same surface"'
it "measures how often a bug that comes and goes appears, so that its absence means something later" 'section "$skill" "Reproduce" | grep -q "how often"'
it "asks the user to reproduce only when an agent cannot" 'section "$skill" "Reproduce" | grep -q "only when"'
it "does not claim a fix for a bug that could not be reproduced" 'section "$skill" "Reproduce" | grep -q "Do not ship a guess"'
it "keeps private text out of the recording it adds" 'section "$skill" "Reproduce" | grep -q "never what the user typed"'
it "lists more than one cause before testing any" 'section "$skill" "Narrow" | grep -q "two to four"'
it "decides by what happened when it ran, and undoes the change of a rejected cause" \
  'section "$skill" "Narrow" | grep -q "by running" && section "$skill" "Narrow" | grep -q "undo"'
it "expects that one symptom can have several causes" 'section "$skill" "Narrow" | grep -q "several causes.*switch each one alone"'
it "says what becomes of data that the bug has already damaged" 'section "$skill" "Fix" | grep -q "already damaged"'
it "leaves no recording or trial change behind when only the cause was asked for" 'body | grep -q "stop after step 2, take out the recording"'
it "does not move the working tree of the user while searching the history" 'section "$skill" "Narrow" | grep -q "git bisect.*separate clone"'
it "confirms the cause by switching the bug on and off" 'section "$skill" "Narrow" | grep -q "on and off"'
it "stops for a new view after three rejected causes instead of trying more fixes" 'section "$skill" "Narrow" | grep -q "three"'
it "fixes the cause and nothing that only might help" 'section "$skill" "Fix" | grep -q "might help"'
it "looks for the same cause in other places" 'section "$skill" "Fix" | grep -q "same cause"'
it "adds a test that fails without the fix when a cheap one exists, and says so when none does" \
  'section "$skill" "Fix" | grep -q "fails without the fix" && section "$skill" "Fix" | grep -q "say so"'
it "checks with the steps that showed the bug, not with other tests" 'section "$skill" "Confirm" | grep -q "same steps"'
it "tries a bug that comes and goes enough times to tell the difference" 'section "$skill" "Confirm" | grep -q "enough times that the earlier rate"'
it "removes the recording it added" 'section "$skill" "Confirm" | grep -q "Remove"'
it "commits only when the user asks" 'section "$skill" "Report" | grep -q "only when the user asks"'

finish
