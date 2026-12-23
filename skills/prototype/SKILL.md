---
name: "prototype"
description: "作る前に1つの疑問へ答えるための、捨てる前提の試作を作るときに使う。画面の見た目や操作感を比べたい、ロジックや状態の動きを触って確かめたい、技術的にできるか・速さや精度が足りるかを測りたい、裏側の構成が成り立つかを通しで確かめたい、というときに使う。「試作して」「プロトタイプ作って」「モック作って」「PoCやって」「これ技術的にできるか試して」「画面を何パターンか見せて」と言われたときに使う。何を作るか自体が決まっていないときはidea-sparring、本番のコードの設計と実装はdesign-handoffを使う。"
---

# Prototype

Build the cheapest thing that answers one question, get the answer, and throw the code away. What stays is the answer.

Reply in the user's language.

## 1. Fix the question

Write these before any code and show them to the user in a few lines. Go on without waiting, unless a wrong guess would change what gets built:

- **Question**: one sentence that can be answered. "Try out X" is not a question; "Can X do Y within Z?" and "Which of these layouts?" are
- **What changes with the answer**: the decision that waits for it. If either answer leads to the same next step, do not build a prototype; say so
- **How it is judged**: who looks at it, which number has to be reached, or what must never happen in how many tries. Decide it now, because after seeing a result it is easy to call it good enough
- **Stop at**: where you stop and report even without an answer, such as one file, or three approaches tried

If documentation, existing code, or a few lines typed into a shell can answer it, do that instead.

## 2. Pick the kind

The kind decides what is made real and what is faked. A wrong kind gives an answer to another question: a beautiful screen says nothing about speed.

| Kind | Question | Real | Faked | Judged by | Read |
| --- | --- | --- | --- | --- | --- |
| Look | Which layout or look is right? | Layout, realistic content | Data, saving, logic | The user, comparing | `references/screen.md` |
| Feel | Is it good to operate? | Input, timing, motion, on the real device | Data, the other screens | The user, operating it | `references/screen.md` |
| Logic | Do these states and rules hold up in awkward cases? | The rules | Screen, storage | The user, walking through cases | `references/logic.md` |
| Feasibility | Can this technology do it, well enough? | The one risky part, with real input | Everything around it | A number or a sample set | `references/feasibility.md` |
| Architecture | Do the parts work together, and hold under load and failure? | The connections between the parts | The content of each part | Measurements and forced failures | `references/architecture.md` |

- Read only the file of the kind you picked
- When two kinds are mixed, split them, and start with the one whose bad answer would stop the project
- Whether one technology is good enough is Feasibility. Whether parts keep their promise together is Architecture
- When it is unclear, take the kind that fits what the user would do with the answer, and say which one you took
- To find out whether anyone needs it at all, code is rarely the cheapest way. Use the `idea-sparring` skill when it is installed, or act the service out by hand first

## 3. Build it to be thrown away

- Put it in one place away from the product code: a `prototypes/<name>/` folder at the root of the repository (or of the working folder when there is none), or a branch that is not merged. When it has to sit inside the app to be judged, give it a name with `prototype` in it, and keep it out of production builds
- Product code never imports from it
- One command, or one file to open, starts it
- Leave out tests, error handling, settings, and abstractions, unless they are the thing being asked about
- State what is faked, on the screen or in the output, so that nobody takes it for a working feature
- No real personal data, no production database, no writes to outside services other than a resource made for this test. Before using a paid service, tell the user the expected cost and get a yes
- Follow the existing look and stack of the project when the answer depends on them. Otherwise take whatever is fastest

## 4. Get the answer

Run it yourself first. Then:

- When the user judges, say how to open it, what to try, and the one thing to decide. Expect "this part of A with that part of B", and make that version if it helps to decide
- When a number judges, show the measured value next to the bar set in step 1, with the conditions. Do not move the bar afterwards

When you reach the stopping point without an answer, stop and report what is known and what the next smallest question is.

## 5. Keep the answer, drop the code

Report in this form (translate the labels when the user's language is not Japanese):

- **疑問**: the question
- **答え**: yes, no, which one, or not known yet, in one sentence. While the user has not judged yet, say that it waits for them, and give your own pick
- **根拠**: what was seen or measured, and under which conditions
- **確かめていないこと**: what was faked, and what the prototype cannot tell
- **次にすること**: go on, change the approach, or drop it

Record it where the decision will be looked for (an Issue, a decision record, the plan) when the user asks or the repository has a place for it. Say where it is, and ask whether to delete it. Delete the prototype only after the user agrees.

When the answer is "go on", write the real version anew: a prototype was built without the checks that production code needs. Carry over the decisions, and small pure logic after giving it tests. For a medium or large change, pass the report to `design-handoff`.
