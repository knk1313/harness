---
description: Review the diff of the current repository with the same lenses and the same output shape every time, without changing anything
argument-hint: [base ref]
---

# review

Review the diff of the current repository and return the result in this session, in Japanese.

## 1. Collect the diff

Base ref given by the user (may be empty): `$ARGUMENTS`

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/review/diff.sh .
```

When a base ref was given, add `--base '<base ref>'`, quoted as one argument. Never fetch.

The first line of the output is a folder outside the repository that holds `diff.patch`, `files.txt`, `meta.txt`, and `omitted.txt`, and also `threat-model.md` when the base has `docs/THREAT_MODEL.md`. Keep the folder.

- exit 3 (`no changes`): answer that there is nothing to review, and stop
- exit 2: show the reason the script printed, and stop

## 2. Review

Read `${CLAUDE_PLUGIN_ROOT}/skills/diff-review/SKILL.md` and follow it with that folder. It decides what to look at, the shape of the output, and how false positives are kept out.

## 3. Hand over the result

Answer in the session, in Japanese. Do not fix anything, and do not post to a pull request or anywhere else. Fixing is a separate task that starts only when the user asks.
