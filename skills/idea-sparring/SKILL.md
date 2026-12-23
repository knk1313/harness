---
name: "idea-sparring"
description: "「こういうの作りたい」「これやりたいんだけど」という段階の構想を、設計やタスクにする前に壁打ちして固めるときに使う。「壁打ちして」「構想を練りたい」「作る前に考えを整理したい」「この構想どう思う？」「そもそも作るべき？」と言われたときに使う。作るものが決まった後の設計と実装の受け渡しはdesign-handoff、タスクへの分解はtask-breakdown、差分の評価はdiff-reviewを使う。"
---

# Idea sparring

Turn a vague wish into a decision: make it, try it small, use something that exists, or drop it. The output is a one-page concept note, not a task list and not code.

Reply in the user's language.

**Do not build, list tasks, or write implementation steps until the user accepts the note.** Two exceptions: a throwaway trial the user agreed to (step 4), and a user who says to skip this and build. In the second case, state your assumptions in a line or two and leave this skill.

## 1. Look before asking

Read what is already there: the conversation, the repository and files the user pointed to, their related work. Search briefly for existing products or earlier attempts, a few searches at most. Give the link for what you found, and say what you could not confirm.

Facts are yours to find; decisions are the user's to make. Never ask for something you could look up.

## 2. Show your reading first

Open with a short guess that the user can correct:

- What should become possible, and for whom
- What they do today instead
- What you found in step 1 that bears on it
- What you are least sure of

Label guesses as guesses. When the user asked what you think of the idea, put your verdict and its main reason before all of this. Put the first round of questions (step 3) in the same message.

## 3. Spar in short rounds

Ask one to three questions per round, only ones that can be answered now. A question that depends on another answer waits for the next round. Attach your recommended answer and its reason to each, so that a short "yes" is enough of a reply.

The one question without a recommended answer is why they want it. Ask it first, openly, unless they already said why: a suggested reason is easy to accept and hides the real one.

Pick from these by what would change the decision most. This is not a checklist to run through.

| Aspect | What to settle |
| --- | --- |
| Real need | A specific recent moment when it would have helped. If none comes up, say so |
| Today's workaround | What it costs now, and whether that is bad enough |
| Existing options | Why using, extending, or combining something that exists is not enough |
| Core | The one thing that makes it worth having even if everything else is cut |
| Not doing | What is deliberately left out |
| Failure | What would make it a failure even if it works as designed |
| Upkeep | Who keeps it going, and what gets less time because of it |

Adjust the pressure to the purpose:

- For customers or a business: press for evidence such as behavior, money, or time spent. Interest alone is not demand
- For the user's own use: one real, repeating annoyance is enough
- For learning or fun: do not demand a market. Ask what they want to learn or enjoy, and look for the most interesting version

Take positions. If the idea is weak, say why, and what would change your mind. Do not praise to be polite, and do not object just to look rigorous.

When the user is tired of questions or tells you to decide, fill the rest with your recommendations, mark them as assumptions, and go on.

## 4. Offer different shapes

Once the need is clear, show two or three options that differ in kind, not only in size. Include the smallest version that would be useful, and include "do not make it" or "use what exists" whenever that is realistic. For each, say what using it is like, what it gives up, and its main risk. Recommend one, and wait for the user to choose.

When words cannot settle a point (how it feels, whether it is possible at all), suggest a throwaway trial instead of more questions. State the single question the trial answers, and build it only if the user agrees. Use the `prototype` skill for it when that is installed.

## 5. Write the concept note

Stop asking when the remaining open points would not change what gets made. Choose the conclusion like this: "make it" when the need has been seen and no open assumption could overturn it, "try it small" when one could, "use what exists" when the core is already covered, "not now" when no real moment of need came up. Then write the note, with headings in the user's language. In Japanese, use these:

```markdown
# <構想の名前>

**結論**: 作る / 小さく試す / 既存のものを使う / 今はやらない — <理由を一文で>

## 誰の、どんな場面のためか
## 今はどうしているか
## 核になる体験
<使う人の目線で、始めから終わりまでを3〜5行>
## やらないこと
## 選んだ形と、選ばなかった形
## うまくいったと言える状態
<見て確かめられる条件を1〜3個>
## まだ仮定のこと
<仮定と、その確かめ方>
```

Keep what the user said apart from what you filled in: anything you filled in goes under 「まだ仮定のこと」. Leave out a section that has nothing to say.

Show the note in the reply. Save it as a file only when the user asks, or when the next step needs a file to read.

## 6. Hand over

Ask what is wrong or missing, and revise. After the user accepts, suggest one next step:

- A medium or large code change → `design-handoff`
- A small code change → make it directly
- Work that is not only code → `task-breakdown`
- An assumption that could overturn the conclusion → test that first
- Decided not to make it → stop here. That is a successful result

When a named skill is not installed, continue with the same purpose without it. Pass the note on, so that the next step does not ask the same questions again.
