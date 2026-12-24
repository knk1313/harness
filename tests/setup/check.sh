#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
script="$root/scripts/setup/check.sh"
merge="$root/scripts/setup/merge-settings.sh"
newrepo() { local d; d=$(tmpdir); (cd "$d" && git init -q .); echo "$d"; }
run() { out=$(bash "$script" "$1" 2>&1); code=$?; }
has() { grep -qF -- "$(printf "$1")" <<<"$out"; }

group "言語の推定"
repo=$(newrepo); mkdir "$repo/api"; echo flask > "$repo/api/requirements.txt"
run "$repo"
it "finds Python from a requirements.txt in a subfolder when no pyproject.toml is there" 'has "info\t言語\t python"'
repo=$(newrepo); mkdir "$repo/api"; echo > "$repo/api/pyproject.toml"
run "$repo"
it "finds Python from a pyproject.toml in a subfolder when no requirements.txt is there" 'has "info\t言語\t python"'
repo=$(newrepo); mkdir "$repo/web"; echo '{}' > "$repo/web/package.json"; echo > "$repo/requirements.txt"
run "$repo"
it "names both languages of a repository that has both" 'has "info\t言語\t node python"'
repo=$(newrepo); run "$repo"
it "says the language is unknown when there is no sign of one" 'has "info\t言語\t 不明"'

group "CLAUDE.md の置き場所"
repo=$(newrepo); mkdir "$repo/.claude"; echo x > "$repo/.claude/CLAUDE.md"
run "$repo"
it "accepts .claude/CLAUDE.md, which Claude Code also reads, so setup does not add a second one" \
  'has "have\t.claude/CLAUDE.md" && ! has "missing\tCLAUDE.md"'
repo=$(newrepo); run "$repo"
it "reports CLAUDE.md as missing when neither place has it" 'has "missing\tCLAUDE.md"'

group "権限と sandbox の設定"
it "reports .claude/settings.json as missing, because setup always adds it" 'has "missing\t.claude/settings.json"'
mkdir "$repo/.claude"; echo '{"model":"opus"}' > "$repo/.claude/settings.json"
run "$repo"
it "reports a settings file without the rules of the template as missing them, not as done" 'has "missing\t.claude/settings.json"'
bash "$merge" "$repo" --write >/dev/null 2>&1
run "$repo"
it "reports it as done once merge-settings.sh has nothing left to add" 'has "have\t.claude/settings.json"'
jq '.permissions.ask += [input.permissions.ask[0]]' "$repo/.claude/settings.json" "$root/templates/setup/retired.json" > "$repo/s" && mv "$repo/s" "$repo/.claude/settings.json"
run "$repo"
it "still calls it done when only a rule of an older template remains, because the user may have kept that on purpose, and names the count" \
  'has "have\t.claude/settings.json\t古いひな型のルールが 1 件残っている"'
echo '{broken' > "$repo/.claude/settings.json"; run "$repo"
it "does not call a broken settings file done" 'has "missing\t.claude/settings.json" && [ "$code" = 0 ]'

group "読み取りだけ"
repo=$(newrepo); before=$(find "$repo" | sort); run "$repo"
it "creates and changes nothing" '[ "$before" = "$(find "$repo" | sort)" ]'

finish
