---
description: Prepare a repository for going public (audit, secret scan, file setup, README proofreading, GitHub settings)
argument-hint: [repository path]
---

# publish

Make a GitHub repository ready to be public. Talk to the user in Japanese. Go through these five steps in order.

1. Audit (read-only)
2. Secret and personal-information scan (read-only)
3. Adding and deleting files
4. Finishing and proofreading the README
5. GitHub settings (changes visible from outside)

Show the results of 1 and 2 to the user first, then go on to 3 and later. This lets the user choose what to fix and reduces rework.

## 1. Audit

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/publish/audit.sh <repository path>
```

It checks the files and the GitHub settings (if `gh` is logged in) and prints an `OK` / `NG` / `--` checklist. `--` marks an item whose necessity depends on the purpose; read the purpose from the README, judge it, and tell the user.

Do not paste the result. Summarize briefly only the `NG` items and the `--` items that need a decision, sorted by which of steps 3 to 5 fixes them.

## 2. Secret and personal-information scan

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/publish/scan.sh <repository path>
```

It searches the current files and the commit history for keys and tokens, email addresses, phone numbers, absolute local paths, files that were deleted but remain in history, and commit author addresses. If gitleaks is installed, it is used too.

The output is candidates, including false positives. Look at the surroundings of each and sort them.

- Dummy values in tests: no problem
- Sample data: replace with fictional values (`example.com`, `000-0000-0000`, and so on). For input-format examples (such as "例：03-1234-5678"), ask the user whether to change them
- Real secrets: tell the user first, and have them **revoke the key and create a new one**. Deleting it from the files leaves it in history and in copies. The user decides whether to remove it from history (`git filter-repo` and so on). It needs a force push and cannot be undone
- Commit author addresses: only tell the user that a personal address appears

## 3. Adding and deleting files

Delete the following. Show the user the list before deleting.

- Working documents (PROGRESS.md, research notes). Move decisions worth keeping to `docs/decisions.md` or similar, then delete. Do not delete a document that code comments refer to
- Unused code, abandoned features, temporary test files
- `.gitignore` entries for the deleted files

Add missing files by following "2. Fill in and place the templates" in `${CLAUDE_PLUGIN_ROOT}/commands/setup.md`.

When going public, add `.github/dependabot.yml` whether or not the repository is open source. The template is `${CLAUDE_PLUGIN_ROOT}/templates/publish/dependabot.yml`; keep only the blocks for the ecosystems in use and set `directory`.

Ask the user whether to publish it as open source (others use it, and Issues and PRs are accepted). Only for open source, add these three from `${CLAUDE_PLUGIN_ROOT}/templates/publish/`. Otherwise do not handle the README's license section, `license` in `package.json`, or private vulnerability reporting.

| Destination | Template | Adjust |
| --- | --- | --- |
| `LICENSE` | `LICENSE-MIT` | Year and copyright holder (`git config user.name`, or the LICENSE of another repository). Ask first whether to use a license other than MIT |
| `SECURITY.md` | `SECURITY.md` | Intended use (local only, or exposed to a network), what is in and out of scope, owner/repo |
| `CONTRIBUTING.md` | `CONTRIBUTING.md` | Turn `{{CHECK_COMMANDS}}` into the check commands. If there is a screen, add the screenshot rule. If AGENTS.md exists, add at its top 「人間向けの一般規約は[CONTRIBUTING.md](CONTRIBUTING.md)を参照。」 |

If `package.json` exists, match `name` to the repository name (keep an npm scope such as `@owner/`) and add `description` and `repository`. For open source, add `license` too.

## 4. Finishing and proofreading the README

Write the README in Japanese. Check that it has the following sections, and write what is missing.

- Opening: what it does in one sentence, and who it is for
- Usage (from installation to the first run), and the runtime environment
- If there is a screen, a picture of the latest screen
- For open source, the license
- If overseas users are expected, README.en.md

When done, proofread the Japanese documents written or changed this time with docs-rules.

## 5. GitHub settings

Set them with the commands in `${CLAUDE_PLUGIN_ROOT}/references/publish/github-settings.md`. These changes are visible from outside, so show the user the list of items and values, get approval, then run.

- About: description, topics, homepage URL
- Disable the Wiki; auto-delete merged branches
- Protect main (Ruleset). Once on, direct pushes to main stop working, so tell the user, and apply it last
- Secret scanning and push protection; Dependabot alerts and security updates
- For open source, private vulnerability reporting
- As needed: template repository, Discussions, GitHub Pages, Release

Make the repository public only when the user clearly asks, as the very last step. What was copied while it was public does not disappear when it goes private again.

## Report

- Split the commits for steps 3 and 4 by kind. Push only when the user asks
- Run `audit.sh` once more at the end, and report the remaining `NG` items and the items left on purpose, with reasons
