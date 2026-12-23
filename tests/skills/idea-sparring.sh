#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
skill="$root/skills/idea-sparring/SKILL.md"
section() { awk -v h="$1" '/^```/{c=!c} !c&&/^## /{f=index($0,h)>0;next} f' "$skill"; }
body() { awk '/^---$/{n++;next} n>=2' "$skill"; }

group "idea-sparring"
it "is written in English, apart from the description, the note template, and references to its headings" \
  '! body | awk "/^\`\`\`/{f=!f;next} !f" | sed "s/「まだ仮定のこと」//g; s/→//g" | LC_ALL=C grep -q "[^ -~]"'
it "comes before design, and says which skill takes over once the thing to make is decided" \
  'grep "^description: " "$skill" | grep -q "作るものが決まった後.*design-handoff"'
it "builds nothing and lists no tasks until the user accepts the note" \
  'body | grep -q "Do not build, list tasks, or write implementation steps until the user accepts the note"'
it "looks up facts itself and asks the user only for decisions" 'section "Look before asking" | grep -q "Never ask for something you could look up"'
it "shows its own reading before the first question" 'section "Show your reading first" | grep -q "guess that the user can correct"'
it "asks at most three questions per round, each with a recommended answer" \
  'section "Spar in short rounds" | grep -q "one to three questions per round" && section "Spar in short rounds" | grep -q "Attach your recommended answer"'
it "does not suggest the answer to why the user wants it, because a suggested reason is easily accepted" \
  'section "Spar in short rounds" | grep -q "openly, without suggesting an answer"'
it "asks for evidence of demand only when the idea is for customers or a business" \
  'section "Spar in short rounds" | grep -q "For customers or a business: press for evidence" && section "Spar in short rounds" | grep -q "For learning or fun: do not demand a market"'
it "lets the user end the questions at any time" 'section "Spar in short rounds" | grep -q "tired of questions"'
it "treats not making it as a real option and a successful result" \
  'section "Offer different shapes" | grep -q "do not make it" && section "Hand over" | grep -q "successful result"'
it "keeps what the assistant filled in apart from what the user said" 'section "Write the concept note" | grep -q "filled in goes under 「まだ仮定のこと」"'
it "works when the skills it hands over to are not installed" 'section "Hand over" | grep -q "not installed, continue"'

finish
