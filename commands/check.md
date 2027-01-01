---
description: Run the checks listed in the Commands table of AGENTS.md, the same way every time
argument-hint: [repository path]
---

# check

Run the repository's checks and report the results. Talk to the user in Japanese.

## 1. Run

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/check/run.sh <repository path>
```

The script reads the first table under `## Commands` (or `## コマンド`) in `AGENTS.md` and runs the rows whose purpose is a check. It finds the command by the `Command` (or `コマンド`) header, and runs it in the directory that a `Directory` (or `場所`) column gives. Without that column, it uses the directory in the sentence before the table, such as 「All commands run in `web/`.」 or 「`web/`で実行する」. Add `--list` to see what would run without running it.

## 2. Report

Pass the result on as it is. Do not add, pick, or rephrase commands, and do not rerun one in another spelling. Tell the user every `skip` with its reason. A command skipped as `needs approval` stays skipped.

## 3. When something fails

For each `FAIL`, show the cause and how to fix it, and get the user's approval before changing anything. Never weaken a check to make it pass (deleting a test, loosening an assertion, editing the command in the table).

If the exit code is 2, no check ran. When the script printed a reason, pass it on. When there is no row for a check the repository has, propose the row to add to the table in `AGENTS.md`.
