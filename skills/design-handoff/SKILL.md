---
name: "design-handoff"
description: "Claude Codeで、上位モデル(Opus/Fable)で設計して計画ファイルに書き、実装はSonnet固定のimplementerサブエージェントに渡すときに使う。中〜大きめの実装の依頼で使う。「設計してから実装して」「設計はOpus、実装はSonnetで」「計画を立てて実装を任せて」と言われたときにも使う。数十行ほどの小さな直しには使わない。"
---

# Design, then hand off the implementation

Use the higher-tier model (Opus or Fable) only for design and review, and leave the implementation to the `implementer` subagent, which runs on `model: sonnet`. The aim is to cut usage without losing quality.

To break the design down, apply the ideas of the task-breakdown skill to an implementation request: a goal hypothesis, deciding the finished state first, the four Whys, working backward, looking up, down, sideways, and diagonally, and So What?. `implementer` makes no design decisions, so the precision of the breakdown becomes the quality of the implementation.

Reply in the user's language.

Prerequisite: the `implementer` agent that ships with this plugin (`harness:implementer`, on `model: sonnet`) can be started. When this skill was installed on its own, use an `implementer` agent the user has set up, such as `~/.claude/agents/implementer.md`. If neither exists, say so before starting the work.

## When not to use it

Do not use this skill for a small change (one or two files, a few dozen lines). Suggest switching with `/model sonnet` and fixing it directly. A subagent rereads the files every time, so a small change costs more this way.

## Overall flow

1. Check the model
2. Form a goal hypothesis
3. Decide the finished state first
4. Settle assumptions and owners with the four Whys
5. Work backward from the finished state to list work units
6. Look for gaps up, down, sideways, and diagonally
7. Cut with So What? and even out the size
8. Write the plan file
9. Hand off to implementer
10. Review and report

## 1. Check the model

Confirm that the current model is Opus or Fable. On Sonnet the design suffers, so suggest switching with `/model opus`. Use Fable only when the user says the design is hard, because Fable counts against both its own weekly limit and the overall weekly limit.

## 2. Form a goal hypothesis

The words of a request often describe a means. Write one sentence on who needs this change and what for.

If `docs/PRODUCT.md` exists, read it first. When the request goes against a principle in it, ask which one gives way before designing. Write the principles that limit this change, and any that gives way, in the Approach of the plan, because implementer sees only the plan.

Breaking down the literal request builds only what was said. Seen from the goal, work that the request never mentions may turn out to be needed (steps before and after, consistency with existing features), and part of what was asked may turn out not to be.

Ask one question, with options, only when you are unsure of the hypothesis and being wrong would mean a lot of rework.

## 3. Decide the finished state first

Before listing work units, decide what has to be true for the work to be done.

- Acceptance criteria: what becomes possible after the change, seen from outside, in a form that can be checked by looking
- How to check: the commands for tests, type checks, lint, and build. If something needs checking by hand, the steps. If `docs/verify.md` exists, name the features in it that this change touches
- Who judges, and by what: the user, CI, PR review, and so on. Follow the review lenses or CONTRIBUTING of the repository if it has them

## 4. Settle assumptions and owners with the four Whys

| Question | What to check | Effect on the plan |
| --- | --- | --- |
| Why This | Does it match the hypothesis from step 2 | If not, correct the goal |
| Why You | Who should do it | Assign owners (table below) |
| Why Now | Deadlines, work before and after, other branches | Decide the order and what is left out this time |
| Why Not Yet | Undecided specs, unclear behavior of existing code, waiting on others | Put the work that resolves it first |

Assign owners as follows.

| Owner | What to give them |
| --- | --- |
| Parent (Opus or Fable) | Design decisions, fixing shared conventions, review |
| implementer (Sonnet) | Implementation that is finished by following the plan, and its tests |
| User | Deciding specs, setting secrets, operating external services, deciding to merge |

Do not hand off to implementer while a spec is undecided. Ask the user, or decide it and write the decision in the plan.

## 5. Work backward from the finished state to list work units

Step back from the finished state one step at a time, asking "for this to be possible, what must be finished just before it?". When you reach the first step, reverse the order and line the steps up.

When existing code needs investigating, first decide the purpose and the stopping point (the question to answer). Do not search widely without one.

## 6. Look for gaps up, down, sideways, and diagonally

| Direction | Question | What it finds |
| --- | --- | --- |
| Up | So What | Work that is missing when seen from the goal |
| Down | Which file changes, and how | Work units that are too coarse or have no place to change |
| Sideways | What can be reused | Precedents in the repository, existing parts, how tests are written |
| Diagonal | Can it be smaller | A way to get one part working first, or to build on an existing mechanism instead of a new one |

## 7. Cut with So What? and even out the size

Ask of each work unit, "what part of the finished state does this move forward?". Cut the ones with no answer.

Bring the remaining units to this size.

- One implementer run finishes it, roughly one to a few files
- No two units change the same file. If they must, run them in order
- The done condition can be checked by looking, such as a check command passing
- The first unit gives form to the shared conventions that later units rely on
- Work for the user is written separately from the implementer units

## 8. Write the plan file

Write `.claude/plans/<date>-<short name>.md` in the form below. Write its text, headings included, in the language the user writes in.

```markdown
# <plan name>

Goal hypothesis: <one sentence>
Finished state: <acceptance criteria>
Check commands: <tests, type checks, lint, build>
Why it is not done yet: <one reason>

## Approach

<why this design, briefly>

## Shared conventions

<fix here what several units use: types, interfaces, function signatures, naming>

## Work units

| ID | Task | Files to change | Done condition | Owner | Order |
| --- | --- | --- | --- | --- | --- |
| U1 | <start with a verb> | <paths> | <a condition that can be seen> | implementer | first |

## Out of scope

<what is not done this time>
```

When the plan is ready, show the user the main points in three to five lines. If the user has already said to go ahead, move on without waiting for confirmation.

## 9. Hand off to implementer

- Call one `harness:implementer` per work unit (or the user's own `implementer`, when this skill was installed on its own). Pass only the path of the plan file and the ID of the unit. Do not paste the conversation or code
- Call units whose files do not overlap in parallel, and units that depend on each other in order
- When implementer returns "途中で停止" (stopped partway), fix the plan file, then hand off the same unit again. Do not take over the implementation yourself

## 10. Review and report

- Use `git diff` to check that the change follows the plan and touches nothing outside the unit
- Run the check commands. When `docs/verify.md` exists, check the running app yourself here, once for the whole change; units that run in parallel would compete for the same app
- If something needs fixing, add it to the plan file and hand the fix to implementer. You may fix only an obvious problem of a few lines yourself
- Report briefly what now works, what remains, and what the user has to decide. Make commits and PRs only when the user asks

## Keeping usage down

- Do not reread every file that implementer read just to review. Judge from the diff and the test results
- Take the report of implementer in its short form, and do not have it return whole files of code
- When one piece of work is finished, suggest `/clear` before the next, unrelated one

## Getting more precise

Use the results of finished plans in the next design. Keep them at the end of the plan file, or where the repository keeps its notes.

- For a unit where implementer stopped, note in one line what the plan lacked and which step (the four Whys, the four directions, and so on) could have found it earlier
- For work added after review, note which question could have found it earlier
- For work that was cut but done in the end, note where the So What? judgment went wrong
