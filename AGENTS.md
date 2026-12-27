# AGENTS.md

An index of the **prohibitions and minimum checks** shared by the AI coding agents that work in this repository (Claude Code, OpenAI Codex, and others). It covers only what an AI must not get wrong when **writing, fixing, or shipping code**.

- **Claude Code**: `.claude/CLAUDE.md` imports it with `@../AGENTS.md`
- **OpenAI Codex**: reads the root `AGENTS.md` directly

## Overview

See `README.md` (tech stack, directory layout).

## Commands

Work from the repository root.

| Purpose | Command |
| --- | --- |
| Script syntax | `for f in scripts/*/*.sh tests/*.sh tests/*/*.sh; do bash -n "$f"; done` |
| JSON validity | `for f in .claude-plugin/*.json .claude/*.json hooks/*.json templates/*/*.json; do jq empty "$f"; done` |
| YAML validity | `ruby -ryaml -e 'ARGV.each { \|f\| YAML.load_file(f) }' templates/publish/dependabot.yml` |
| Tests | `for f in tests/*/*.sh; do bash "$f"; done` |
| Plugin validation | `claude plugin validate .` |
| Try the commands | Run each `/harness:` command in an empty repository |

## Verify before finishing

Before replying "done", run the tests, lint, and build from the table above, and write the results in the reply. After changing a screen, open it and check. If a check could not be run, say so.

Before opening a PR, review the diff in a fresh context (in Claude Code, `/code-review`; for changes that touch auth or input handling, also `/security-review`). If the same finding keeps recurring, add it here as a rule.

## Specs live in tests

**Do not write code comments.** Write specs, assumptions, and trade-offs (what was chosen and what was dropped) in tests as contracts, precisely and in detail.

- Write the contract before choosing an implementation; choose the trade-off that fits the contract
- Work test-first. When adding or changing behavior, write the contract test first, confirm it fails, then implement until it passes
- Name each test with a sentence stating the condition it satisfies, in English (example: `returns 401 for an expired token`)
- Put boundaries, failure behavior, and what is deliberately not done into the contract, not only the happy path
- For existing comments, only in places you touch: move the content into a contract test, then delete the comment. Leave comments in untouched places
- Exceptions that may be written: text that tools read (shebang, markers that silence lint or type checks, license notices, docstrings that generate API reference)

## Templates

Change `templates/` and `.claude/settings.json` only when the task is about them, not in passing. `.claude/settings.json` asks a human before every Edit or Write tool call there; start the session at the repository root, or the rule does not match. The sandbox denies shell writes such as `sed -i` there. Run the git commands in `sandbox.excludedCommands` (`switch`, `pull`, `stash`, ...) alone: chained with `&&`, they stay inside the sandbox and can leave `templates/` half switched with exit 0.

## Git

`permissions` in `.claude/settings.json` decide what git commands run; where this text and the settings disagree, the settings win. Do not work around a rule with another spelling such as `git -C`.

- Allowed, no prompt: `status`, `diff`, `log`, `branch`, `add`, `commit`, `checkout -b`, `switch`, `clone`, `stash`. Use `switch` to change branches. Commit in small units, one kind of change per commit
- Asked in Manual and auto mode alike, a human approves each time: `branch` with `-D`, `-d`, `--delete`, `-f`, `--force`, `-m`, or `-M` right after it, `stash drop`, and `stash clear`. An unattended run stops here, so leave these to a human
- Left to the permission mode (Manual asks a human, auto lets the classifier review it): other forms of `checkout`, `push` to a working branch, `fetch`, `pull`, `reset`, `rebase`, `merge`, `clean`, `submodule`, and `gh`
- Denied: force push, deleting remote branches, pushing to `main` or `master`, `checkout --`, `checkout <rev> -- <path>`, `checkout .`, `checkout` with `-f` or `--force`, and `switch` with `-f`, `--force`, or `--discard-changes` (they discard changes)

Do not push or create a PR unless a human asks; a request to finish the work up to a PR is that request. Do not merge a PR unless a human asks for that PR.

## Documentation

**When documentation and existing code disagree, the code that runs is right.**

- When you change code, fix the documentation that describes it in the same change
- For other disagreements, if the correct content can be confirmed from the code and fits in one section, fix it on the spot and say so in the reply
- If the code may be the wrong one, if the fix changes policy or spec, or if it spans more than one section, do not fix it; list it in the final reply
- Do not add too much information. Do not write what the code already shows; link to other documents instead. Before adding, check whether an old passage can be deleted
- Keep each Markdown file, AGENTS.md included, within 10,000 characters (count with `wc -m` in a UTF-8 locale). If a change would newly exceed it, cut or split the file and link. A file already over the limit must not grow when touched

## Conventions

- **Commit messages**: write them in Japanese. Start the first line with a type prefix such as `feat:` (`feat`, `fix`, `refactor`, `perf`, `chore`, `docs`, `test`, `ci`)
- **Issues**: give the title a type prefix. Pick a template from `.github/ISSUE_TEMPLATE/` (`機能追加.md` or `バグ修正.md`) and fill in every item under its heading structure. Use `機能追加.md` for research tasks
- **PRs**: fill in every item under the heading structure of `.github/pull_request_template.md`
- **Code comments**: do not write them (see "Specs live in tests"). Write test names in English. Write the comments and docstrings that are allowed as exceptions in Japanese
