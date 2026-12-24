---
name: "bug-fix"
description: "原因がまだ分からないバグ（落ちる、固まる、遅くなる、入力がおかしい、たまに起きるなど）を、再現、原因の絞り込み、最小の修正、同じ手順での確認の順で直すときに使う。「このバグ直して」「また固まった」「たまに落ちる」「直したはずなのにまた出る」「原因を調べて直して」と言われたときに使う。原因も直す場所も分かっている小さな直し、新しい機能の実装、レビューの指摘への対応には使わない。"
---

# Bug fix

Find the cause with evidence, fix that, and show it with the steps that showed the bug. A bug that comes back was usually fixed at a guess.

Reply in the user's language. **Do not change product code before you have seen the bug**, except for recording added to find it. If the user asks only for the cause, stop after step 2, take out the recording and the trial changes, and report.

## 1. Reproduce

Write down what happens, what should happen, and since when. Look for earlier fixes of the same thing in the Issues and `git log`: they show what has already been tried.

- Reproduce it on the same surface where it was reported: the app, not a unit test of the part you suspect. When the report does not say where and nobody can answer, try every entrance a user can reach, and state the assumption in the report. Use the `verify-app` skill or the testing document of the repository to run it, when there is one
- Shorten the steps until each one is needed, and put them in a script when they can be run by a program
- For a bug that comes and goes, tighten the conditions (load, timing, amount of data, repeated input), and record how often it appears, such as 4 in 20. Without that number, a later run without the bug means nothing
- For something slow or frozen, measure first: how long, under which conditions, and where the time goes by a profile or a stack sample
- Ask the user only when it needs their device, account, or hands (such as a Japanese input method), and say why. Give the shortest steps and what to send back

When it does not appear, add recording at the points that would tell the causes apart, and let it catch the next one. Record kinds, times, and states, never what the user typed or other private text. Do not ship a guess as a fix: report what was ruled out, what is recorded now, and what to do when it happens again.

## 2. Narrow down the cause

1. Write two to four possible causes, each with what would be seen if it were true and what would be seen if not. Take one from what changed recently (`git bisect` when a good version is known, in a separate clone in the temp directory so that the working tree of the user stays as it is)
2. Test first the one that splits the rest best, not the one that is easiest to fix. Decide by running it, not by reading the code and finding it plausible
3. Test a cause in a copy or a worktree, not in the files the fix will go into. When it is rejected, undo what was changed to test it, and note the result in one line
4. Call it the cause only when you can turn the bug on and off with it, including why it appears only sometimes. One symptom can have several causes: switch each one alone, and look for what still happens with all of them off

After three rejected causes, stop adding more of the same kind. Go back to what was actually observed, question the step that everybody assumed, and record more. When that gives nothing new either, report to the user instead of continuing.

## 3. Fix the cause

- Make the smallest change that removes the cause. Leave out anything that only might help: an extra check, a retry, a longer wait. Each hides the next bug
- When only the symptom can be removed for now, say so, and name what is left
- Look for the same cause in other places. Fix them when it is the same small change; otherwise list them
- Add a test that fails without the fix, and run it both ways. When the only possible test is slow or unreliable, leave it out and say so
- When the fix changes the design, the data format, or what happens on an error, show the plan first; with nobody to ask, keep to the smallest change that can be undone, and say so in the report. Say what becomes of data the bug has already damaged. For a medium or large change, pass the cause and the steps to `design-handoff`

## 4. Confirm

- Run the same steps as in step 1, on the same surface. Other tests passing does not show that this bug is gone
- For a bug that comes and goes, run it enough times that the earlier rate would almost surely have shown it: about four times the inverse of that rate, so 20 clean runs after 4 in 20, and 800 after 1 in 200. When that is too many, raise the rate first by tightening the conditions. For something slow, show the number before and after, under the same conditions
- Check what sits next to the change, then run the checks of the repository
- Remove the recording, unless the user wants to keep it

## 5. Report

(Use these labels in Japanese, and their translation in another language.)

- **何が起きていたか**: the steps, and how often
- **原因**: the mechanism, and the evidence for it
- **直し方**: what was changed, and why there
- **確かめたこと**: the result before and after
- **残っていること**: what was not checked, the same cause elsewhere, data already damaged, or only the symptom removed

Commit or open a PR only when the user asks. Then put the failing test and the fix in the same PR, the test first when the repository keeps them apart.
