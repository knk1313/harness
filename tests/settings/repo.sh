#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
s="$root/.claude/settings.json"

in_layer() { jq -e --arg r "$2" ".permissions.$1 | index(\$r) != null" "$s" >/dev/null 2>&1; }

group "harness 自身の設定"
it "the repository settings are valid JSON" 'jq empty "$s"'
it "the repository settings are tracked by git, so the protection travels with the repository" \
  '(cd "$root" && git ls-files --error-unmatch .claude/settings.json >/dev/null 2>&1)'

group "テンプレートは必要なときだけ変える"
it "Edit under templates/setup asks, so a human approves every Edit or Write to what setup installs" \
  'in_layer ask "Edit(/templates/setup/**)"'
it "Edit of the repository settings asks, so the protection itself cannot be loosened in passing" \
  'in_layer ask "Edit(/.claude/settings.json)"'
it "no rule names a path under Write, because Claude Code matches Write only against Edit path rules" \
  '[ "$(jq "[.permissions[][] | select(startswith(\"Write(\"))] | length" "$s")" = 0 ]'
it "the paths start with a single /, which Claude Code reads from the folder the session starts in, so the session must start at the repository root" \
  '[ "$(jq "[.permissions.ask[] | select(startswith(\"Edit(\")) | select(startswith(\"Edit(/\") and (startswith(\"Edit(//\") | not) | not)] | length" "$s")" = 0 ]'
it "templates/setup is neither allowed nor denied, so the ask always reaches a human and the change stays possible" \
  '[ "$(jq "[.permissions.allow[]?, .permissions.deny[]? | select(test(\"templates\"))] | length" "$s")" = 0 ]'
it "the settings do not set a default mode, because bypassPermissions would skip ask" '! jq -e ".permissions.defaultMode" "$s" >/dev/null'

finish
