---
name: "create-pr"
description: "Prepare and create or update a GitHub pull request for the current repository change. Use only when the user explicitly asks to open, draft, or refresh a PR, not when they only want the PR text, a commit, or a review. Follows repository Git procedures and uses its PR template, or a short default form when there is none."
---

# Create a GitHub pull request

Create or update a PR for the user's requested change. Keep the PR limited to that change, use the repository's installed PR template as the source of truth when it has one, and verify the resulting PR.

For work with several stages, track progress with the task list (TaskCreate / TaskUpdate): inspect → validate → commit and push → create or update PR → verify.

## 1. Read repository instructions first

1. Identify the repository root (`git rev-parse --show-toplevel`) and read applicable repository instructions: `CLAUDE.md` files (repository root, parent directories, and subdirectories touched by the change), `.claude/` rules, `AGENTS.md` if present, `CONTRIBUTING.md`, and other Git workflow documentation. Follow their precedence and scope rules; a more specific `CLAUDE.md` applies to its subtree. Apply repository-specific procedures for choosing/creating/switching branches, worktree setup, staging, commit conventions, and pushing. Do not substitute generic Git habits for documented repository procedures.
2. If required instructions are missing or conflict in a way that cannot be reconciled with higher-priority guidance, stop before branch creation, staging, committing, pushing, or PR mutation. Report what is missing or conflicting. Read-only inspection may continue.
3. Run `git status` and check the current branch/worktree before changing anything. Preserve pre-existing user changes. If changes are on the default branch or another shared/unsuitable branch, create a working branch (or use the repository's dedicated worktree/branch procedure) before committing; never commit directly to the default branch. Do not move, stage, or include unrelated changes.

## 2. Apply the narrow Git-operation exception

This exception applies only when the user, in this conversation, explicitly asked to create or update a PR, or ran this skill by name. The skill being loaded is not a request. Without one, do not create a branch, stage, commit, push, or touch a PR: ask whether to go ahead. If the user wants only the PR text, read the change, write the text in the reply, and do not create a branch, stage, commit, push, or touch a PR.

With that request, even if repository guidance says agents must not perform Git operations, that restriction does not prohibit the Git operations required by this skill **inside the dedicated working branch/worktree**: create or switch to a working branch following repository procedures, stage only the intended changes, commit them using the required conventions, and push the branch. This is a narrow exception only for the PR workflow explicitly requested by the user. It does not override other repository instructions, authorize unrelated Git changes, or permit operations outside the dedicated branch/worktree. Continue to follow all other applicable instructions and safety limits.

Safety limits that always apply:

- Never use `git push --force` / `--force-with-lease`, `git reset --hard`, `git rebase`, or branch deletion unless the user explicitly asks for that specific operation.
- Never skip hooks (`--no-verify`) or bypass signing. If a pre-commit hook fails, fix the cause and create a **new** commit; do not `--amend` a commit that may already be pushed.
- Do not change Git config.
- Interactive flags (`git rebase -i`, `git add -i`, `git add -p`) are not available; do not use them.
- If a permission prompt blocks a Git or `gh` command, let the user decide; do not look for a workaround.

## 3. Inspect the change and checks

1. Review the full diff against the intended base, including staged and unstaged changes (`git diff <base>...HEAD`, `git diff`, `git diff --cached`, `git log <base>..HEAD`). Inspect changed files and relevant context. Remove unrelated changes from the PR scope without discarding user work; if separation is not safe, stop and explain.
2. Check repository instructions (`CLAUDE.md` often lists the test/lint commands) and project scripts (`package.json`, `Makefile`, `composer.json`, `pyproject.toml`, CI workflows under `.github/workflows/`) to choose appropriate validation. Run checks relevant to the change and required by repository instructions. Report any unavailable or failing checks accurately; do not claim unrun checks passed.
3. Before publishing, review the final diff for accidental files, secrets (`.env`, credentials, `.claude/settings.local.json`, API keys), generated noise, unrelated edits, and consistency with the user's request. Resolve issues before staging/committing.

## 4. Commit and push

1. Stage files by explicit path (`git add path/to/file ...`). Do not use `git add -A` or `git add .`, which can pick up unrelated or secret files.
2. Write the commit message following repository conventions (check `git log` for the existing style, e.g. Conventional Commits). Pass multi-line messages with a HEREDOC so formatting is preserved:

   ```bash
   git commit -m "$(cat <<'EOF'
   feat: short summary

   Optional body.
   EOF
   )"
   ```

   Add the Claude Code attribution trailer (e.g. `Co-Authored-By:`) only as the session or repository instructions specify; repository and user instructions take precedence.
3. Push with upstream tracking: `git push -u origin <branch>`.

## 5. Build the PR body from the installed template

1. Locate the active PR template in the repository, prioritizing GitHub's installed locations such as `.github/pull_request_template.md`, `.github/PULL_REQUEST_TEMPLATE.md`, `.github/PULL_REQUEST_TEMPLATE/`, `docs/pull_request_template.md`, the repository root, or paths configured by the repository. During setup, the canonical template is normally installed at `.github/pull_request_template.md` from the repository setup template asset.
2. Read the actual template from the target repository every time with the Read tool. Do not copy a remembered template, invent a replacement format, or omit its sections. If multiple templates exist, use repository instructions or the user's selection to choose (ask with AskUserQuestion if the user is present). If you still cannot tell which of several templates applies, stop before creating/updating a PR and report it.
3. If no template exists, do not stop. Unless repository instructions define another structure, use this default form, in the language that the repository uses for its PRs and commits:

   - **Summary**: what changes and why, in one to three sentences.
   - **Changes**: the main changes, as a list.
   - **Testing**: the checks that were run and their results, and what was not checked.
   - **Risks**: what could break, and how to revert. Write "none known" if there is nothing.

   Do not add a template file to the repository for this, and say in the report that the default form was used.
4. Fill every section while preserving headings and required structure. Use verified facts only: summarize changes, list checks and results, describe risks and rollback, link relevant issues, and include screenshots only when applicable. Remove instructional comments/placeholders only when the template expects them to be replaced. Do not fabricate issue numbers, results, or risk claims.
5. Write the filled body to a temporary file and pass it with `--body-file`, rather than inlining a long body in the command. Append the PR attribution line only as session or repository instructions specify.

## 6. Detect and handle existing PRs

1. Identify the repository (`gh repo view --json nameWithOwner,defaultBranchRef`) and compare the current head branch with open PRs before creating one (`gh pr list --head <branch> --state open --json number,url,title,baseRefName,headRefName,body`, and `gh pr view` for details). If `gh` is unavailable or unauthenticated, use an authenticated GitHub connector if one exists; otherwise stop and report it.
2. If an open PR already exists for this branch and change, update that PR's title/body as needed (`gh pr edit <number> --title ... --body-file ...`), preserving useful existing context and still conforming to the current template or default form. Do not create a duplicate.
3. If a related PR exists on another branch, or the match is ambiguous, inspect it and avoid creating a duplicate; stop and report the ambiguity if the correct PR cannot be determined.
4. If no matching PR exists, create one using the filled body (`gh pr create --base <base> --head <branch> --title ... --body-file ...`). Respect repository policies for draft status (`--draft`), reviewers, labels, and base branch; do not invent assignments or broaden the request.

## 7. Verify and report

After creation/update, fetch the PR (`gh pr view <number> --json url,title,state,baseRefName,headRefName,body,commits`) and verify its URL, title, base/head, state, and body. Confirm the pushed branch contains the intended commit(s) (`git log origin/<branch>`), and check that the PR diff contains only the intended changes (`gh pr diff <number> --name-only`). Report the PR link, whether it was created or updated, checks and outcomes, and any remaining limitations. If verification fails, state exactly what could not be confirmed.
