---
name: "verify-app"
description: "アプリやCLI、APIを実際に動かして、変更した機能が使う人の操作で動くかを証拠つきで確かめるときに使う。確かめる手順がリポジトリになければ、調べて docs/verify.md に書く。「実際に動かして確かめて」「動作確認して」「画面で見て」「動いてる証拠がほしい」「動作確認の手順を作って」と言われたときに使う。テストやlintを動かすだけなら/harness:check、コードを読むだけの評価はdiff-review、原因の分からないバグの調査には使わない。"
---

# Verify the app

Run the real app, use it as its user does, and bring back evidence. A passing build says the code compiles, not that the feature works.

Reply in the user's language.

## 1. Find how this repository is checked

Look for `docs/verify.md`, then for anything else that does the job: end-to-end or smoke tests, a testing document, a script that starts the app with test data, a page that lists the components.

- **Use what is there first.** When an existing test already drives the changed feature, run it, and go on by hand only for what it does not cover
- When another document already explains how to run and check the app, follow it and add what is missing there; do not write `docs/verify.md` beside it
- When there is nothing and the user asked for the procedure, write it (step 2), then check with it (step 3). When the user only wants a change checked, or another skill called this one, check first (step 3) and offer in the report to save the steps that worked

Find the answers in the repository: which surface the user touches, how it starts, how it can be operated by a program, what can be recorded, and whether a second copy can run next to the one the user has open. Ask only for what cannot be found, such as a test account.

Pick the simplest way to operate it that the project already has:

| Surface | How to operate it |
| --- | --- |
| Web page | The browser test tool of the project, or else a headless browser |
| Command line, terminal app | Run it with real arguments. For a screen that redraws, use a terminal multiplexer or a pseudo terminal |
| API, service | Real requests to a local instance |
| Desktop, mobile | The test hook or debug port of the app, a simulator, or the computer-use tool when there is one |
| Library | A small program that uses it as a caller would |

When the project has no such tool, do not add one to its dependencies. Install it outside the repository, at a version that fits the browser already on the machine, and note that version.

A sandbox can cut a command off from the app that another command started. Start, operate, and stop the app inside one command or script then. When the app still cannot be reached, compare with a request from inside the same command before blaming the app; report it as not checked because of the sandbox, and name the setting the user could change (`sandbox.network.allowLocalBinding` on macOS, `sandbox.excludedCommands` elsewhere). Do not change the settings yourself.

## 2. Write the steps when there are none

Write `docs/verify.md` for an agent that has never seen the app. In Japanese, use this form (translate the headings for a repository in another language):

```markdown
# 動作確認

## 起動

<空の状態から、試験用のデータが入って使えるようになるまでのコマンド>

## 使える状態の見分け方

<起動が終わったと分かる印。動いているのが自分の起動したものだと確かめる方法>

## 操作

<操作の道具と、このリポジトリで実際に使う名前やコマンド>

## 証拠

<何を残すか、どこに置くか>

## 片付け

<自分が起動したものだけを止め、試験用のデータを消すコマンド>

## 確かめる機能

| 機能 | たどり着き方 | 操作 | 動いたと言える状態 |
| --- | --- | --- | --- |
```

- Start with the three to five features that matter most. Add a row when a feature is added, not all at once
- Point to elements by label, role, or command name, not by position on the screen
- Put a sequence that is run every time into a script, where the repository keeps its scripts (`scripts/` when it has none), and show its command in the document
- Link to commands that are already in `AGENTS.md` instead of repeating them

Run the whole document once, from start to clean-up, with one feature. When a feature was asked about, use that one, so that this run is also its check. Fix what fails. Steps that were never run are a draft; say so if some of them could not be run here.

If `AGENTS.md` does not mention the document, show the user this line for its section on checking, in the language of that file, and add it after a yes: "If `docs/verify.md` exists, check the features your change touches with it, once, when the whole change is finished." When there is no `AGENTS.md`, or no answer, only put the line in the report.

## 3. Check the change

1. Say in one line what should be seen when it works, before running anything. When nothing was changed, check the named feature in the current version
2. Start the app from the version under test, and confirm that the instance is that one and not an older one left running
3. Do it the way a user reaches it, from the entrance to the result. Do not call an internal function or set the state directly to skip steps
4. Record the state before and after the action, and the side effects: the file written, the row added, the request sent. The last screen alone does not show what caused it
5. Try the awkward case that fits the change (empty, long, twice, cancelled, Japanese input), and one case next to it that must not have changed
6. Open every screenshot or recording you intend to show. A blank or wrong picture saves without an error too
7. Stop only what you started, by its process ID and not by name, copy what serves as evidence out of the test data, then remove the test data and keep the evidence

No production data, no real accounts, no messages or payments to outside services. When a feature can only be tried that way, leave it unchecked and say so. A dry-run mode may still write or connect, so check what it skips before relying on it.

## 4. Report

- **Result**: works, does not work, or unclear, for each thing that was checked. An unclear result, a passing build, or a check of something else does not count as verified
- **Evidence**: the steps, and the place of the picture or the part of the output that shows it
- **Found**: anything wrong or odd that is not what was asked about, with the steps. Leave it out when there is nothing
- **Not checked**: what was left out, and why (another OS, a real device, an outside service)

For what an agent cannot operate, give the user the exact steps and what to look for, and keep it as short as possible.

Do not fix what you find unless fixing was the task. Do not commit the evidence unless the user asks, because a picture can hold private data. When this is part of a PR, put the result in its testing section.
