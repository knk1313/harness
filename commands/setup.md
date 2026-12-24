---
description: Add the missing development base files (Issue/PR templates, AGENTS.md, permission rules, sandbox) to a repository
argument-hint: [repository path]
---

# setup

Add only the missing base files for development to the repository. Talk to the user in Japanese.

## 1. Find what is missing

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/setup/check.sh <repository path>
```

Decide from the table which `missing` items to add, and show the user a list. If the user says "everything" or "the usual set", add everything in the table.

| File | When to add |
| --- | --- |
| `.gitignore` | Always. Add first |
| `.env.example` | When the code reads environment variables |
| `AGENTS.md`, `CLAUDE.md` | Always |
| `.github/ISSUE_TEMPLATE/`, `.github/pull_request_template.md` | Always |
| Permissions and the sandbox in `.claude/settings.json` | Always |
| `docs/PRODUCT.md` | Never from here, even when the user says "everything". It needs research and answers from the user, so if it is missing, suggest the `product-doc` skill in the report |

Never rewrite or delete an existing file, because it holds what the user added. Handle it in one of three ways.

- Append without asking: the missing lines of `.gitignore` and the missing sections of `AGENTS.md`. Add them at the end and say so in the report
- Leave without asking: when it already does the template's job (example: CLAUDE.md contains only `@AGENTS.md`)
- Ask first: when existing content has to be changed, moved, or deleted

If `AGENTS.md` holds only a tool's rules (for example from `create-next-app`), keep that at the top and add the missing sections below.

## 2. Fill in and place the templates

The templates are in `${CLAUDE_PLUGIN_ROOT}/templates/setup/`. Fill `{{...}}` by reading the repository, and ask the user for what cannot be filled.

| Destination | Template | Adjust |
| --- | --- | --- |
| `.gitignore` | `gitignore-base` | Add language entries (Node: `node_modules/`, `dist/`. Python: `.venv/`, `__pycache__/`). If an existing `.env*` line excludes `.env.example`, add `!.env.example` |
| `.env.example` | none | List the variable names with empty values, and one line of purpose for each |
| `AGENTS.md` | `AGENTS.md` | Turn `{{COMMANDS}}` into a table of install, test, lint, build, and run commands, taken from `package.json`, `Makefile`, and the README. Delete rows with no command. If the build also checks types, write "Build (includes type check)". Keep the "Specs live in tests" section even when the repository has no tests |
| `CLAUDE.md` | `CLAUDE.md` | As is. If only CLAUDE.md exists, ask whether to move its content into AGENTS.md |
| `.github/ISSUE_TEMPLATE/` | `ISSUE_TEMPLATE/` | As is |
| `.github/pull_request_template.md` | `pull_request_template.md` | As is |

The AGENTS.md rules (do not operate git, the commit prefixes, and so on) are the user's usual rules. If the repository has different rules, rewrite to match them.

## 3. Add the permissions and the sandbox

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/setup/merge-settings.sh <repository path>
```

It prints what it adds: rules (`+ layer rule`) and sandbox values (`+ sandbox key value`). It also prints the rules it removes (`- layer rule`): only those an older template added and `templates/setup/retired.json` lists, from the layer listed there. A rule the user wrote with the same text is removed too, so show the `-` lines one by one and ask which to keep. For each one to keep, add `--keep "<layer> <rule>"` to both runs, the listing and `--write` (example: `--keep "ask Bash(curl *)"`). A kept rule is not remembered, so the next setup lists it again. Existing settings are kept, including sandbox values the user set; a kept value that differs from the template is shown as `= sandbox key value (kept; template: ...)`, so tell the user about it (for example, the sandbox stays off). The sandbox confines Bash commands at the OS level; tell the user that commands needing a network host not in `sandbox.network.allowedDomains` will ask in Manual mode and go to the classifier in auto mode, and that a tool that fails inside it can be added to `sandbox.excludedCommands`. Show the list to the user, get approval, then run the same command with `--write`.

Tell the user how the rules work with the permission mode. Commands no rule names, such as `npm install`, `git push` to a working branch, `gh`, and `rm`, are left to the mode.

| Way of working | Start with | What happens to those commands |
| --- | --- | --- |
| Watching as it goes | `claude --permission-mode default` (Manual) | A human is asked |
| Leaving it to finish | `claude --permission-mode auto` | The auto mode classifier reviews them, and nobody is asked unless it keeps blocking |

`ask` rules prompt in both modes. Recent versions of Claude Code start in auto mode, so someone who wants to be asked has to choose Manual. `defaultMode` set to `auto` has no effect in a repository's settings, so setup does not write it.

Tell the user not to use `bypassPermissions`, because `ask` is skipped in that mode. In an untrusted repository `allow` is ignored, so after writing, tell the user to open that repository once and trust it.

## 4. Check and report

- Run `check.sh` again and report the remaining `missing` items with reasons
- Report the files added and the places where a `TODO` remains
- Commit only when the user asks, split by kind (example: `chore: Issue と PR のテンプレートを追加する`)
