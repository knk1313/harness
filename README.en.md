# harness

[日本語](README.md)

A set of commands for developing with Claude Code.

## Requirements

- Claude Code is the only runtime
- The only dependencies are bash, jq, and standard commands

## Principles

- Protect safety with mechanisms. Do not let the model decide what is allowed
- Make what must happen every time a mechanism. Do not ask for it in prose
- Put procedures in commands and norms in AGENTS.md
- Keep what is read every time to a minimum
- Do by machine what a machine can do. Do not add rules in prose
- Skills used for development live in harness. General-purpose skills live in [skills](https://github.com/knk1313/skills)

## Install

```text
/plugin marketplace add knk1313/harness
/plugin install harness@harness
```

## Commands

Call a command with the `/harness:` prefix.

| Command | What it does |
| --- | --- |
| `/harness:check` | Runs the checks in the Commands table of AGENTS.md and reports them in a fixed format. Skips commands that the permission settings would ask about or deny, or that need a review by a human or the auto mode classifier |
| `/harness:setup` | Adds the missing base files (AGENTS.md, CLAUDE.md, .gitignore, Issue and PR templates), the permission rules, and the sandbox settings |
| `/harness:publish` | Runs the pre-release audit, the secret scan, file setup, README proofreading, and the GitHub settings |
| `/harness:review` | Reviews the diff with fixed lenses and returns the result in the session (read-only) |

## Skills

Claude reads these on its own when a request matches.

| Skill | What it does |
| --- | --- |
| [idea-sparring](skills/idea-sparring/SKILL.md) | Talks a rough idea through before design and writes a one-page concept note. Not making it is a valid result |
| [diff-review](skills/diff-review/SKILL.md) | Reviews a diff with fixed lenses. Uses `docs/THREAT_MODEL.md` as it was before the change, when it exists, and says so when it could not read every file. `/harness:review` reads it too |
| [verify-app](skills/verify-app/SKILL.md) | Runs the real app and checks the changed feature with evidence. Writes the steps to `docs/verify.md` when there are none |
| [prototype](skills/prototype/SKILL.md) | Builds a throwaway prototype that answers one question. How it is built and judged depends on the kind: look, feel, logic, feasibility, or architecture |
| [design-handoff](skills/design-handoff/SKILL.md) | Designs with a higher-tier model, writes a plan file, and hands the implementation to [implementer](agents/implementer.md) |
| [bug-fix](skills/bug-fix/SKILL.md) | Reproduces a bug, narrows the cause with evidence, makes the smallest fix, and confirms it with the same steps. Never calls an unreproduced bug fixed |
| [product-doc](skills/product-doc/SKILL.md) | Turns research and a few questions into `docs/PRODUCT.md`, the principles of the product. Review and design read it when it exists |
| [create-pr](skills/create-pr/SKILL.md) | Creates or updates a PR following the repository procedures and PR template |
| [unattended-run](skills/unattended-run/SKILL.md) | Settles when it is done, then works to that point while you are away. Logs each decision in one row and hands back what is yours to decide |
| [session-retro](skills/session-retro/SKILL.md) | Reads the record of finished work and proposes fixes to the environment where it got stuck. Applies only the ones you pick |

## Checks after an edit

Without any command, a hook runs after `Write` and `Edit` and checks only the changed file. A failure goes back to the model.

- `.sh`: `bash -n` (skipped when the shebang is not bash or sh)
- `.json`: `jq empty` (skipped for files that customarily hold comments, such as tsconfig)
- `.md`: reports a file over 10,000 characters when the repository's AGENTS.md sets that limit

Files rewritten by the shell are not checked. To stop the hook, disable harness in `/plugin`, or set `disableAllHooks` (which stops every hook).

## Usage breakdown

Shows what used your tokens, from the session records on your machine (read-only). It is not a command, so run it from a clone of this repository.

```text
bash scripts/usage/report.sh [--days N] [record directory]
```

- Defaults to the last 7 days and `~/.claude/projects`. Needs bash and jq
- Shows tokens by model, project, and day, calls by tool, the amount of output per Bash program, files read again and again, and context added by hooks and the like, split into the main session (main) and subagents (sub). The output is in Japanese
- `edits` is the number of editing tool calls (Edit, Write, and so on) that model made
- It prints no message text or command arguments. For Bash it prints only the program (such as `npm test`), and counts a chain under its first command. It hides words shaped like a key, but a password that looks like an ordinary word, typed as a command, cannot be told apart and is printed. It does print file and directory paths, so check them before sharing
- The record format is not officially guaranteed, so a Claude Code update can leave numbers out

## Measuring the review

Compares `diff-review` with a plain "review this" on the same diffs. `evals/diff-review/` holds diffs with a planted bug and diffs with nothing to fix. Run it after changing the skill or the model to check by numbers that it still finds what it did.

The current cases are small, and a review without the skill finds nearly all of them too. To see a difference, add what a real review missed as a case (`before/` for the old files, `after/` for the new ones, `expect.json` for the place, and `also` when the bug can be fixed in another place too).

```text
bash scripts/evals/review.sh run [--runs N] [--model name] [--case name] <result directory>
```

- It calls `claude -p` cases × 2 × N times, so it uses your quota. `--budget` caps the cost of one call (2 dollars by default)
- Running it again with the same result directory runs only what is missing or failed. Use another directory after changing the model, the cost cap, the skill, or the cases
- Only findings marked as must-fix count. A matching place counts as found; the explanation itself is not judged

## Layout

| Path | Contents |
| --- | --- |
| `commands/` | Command procedures |
| `skills/` | The skills themselves |
| `agents/` | Subagents the skills call. `implementer` implements one work unit of a plan on Sonnet |
| `hooks/` | Settings for the hooks that run automatically |
| `scripts/` | Scripts the commands, skills, and hooks call, and the usage report you run by hand |
| `templates/` | Files the commands fill in and place |
| `evals/` | Diffs and answers for measuring the review |
| `tests/` | Contract tests for the scripts and templates |
| `references/` | Material the commands read only when needed |
