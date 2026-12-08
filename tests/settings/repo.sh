#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
s="$root/.claude/settings.json"
tpl="$root/templates/setup/settings.json"

in_layer() { jq -e --arg r "$2" ".permissions.$1 | index(\$r) != null" "$s" >/dev/null 2>&1; }

group "harness 自身の設定"
it "the repository settings are valid JSON" 'jq empty "$s"'
it "the repository settings are tracked by git, so the protection travels with the repository" \
  '(cd "$root" && git ls-files --error-unmatch .claude/settings.json >/dev/null 2>&1)'
it "the repository settings hold every template rule in the same layer, so the Git section of AGENTS.md is true here" \
  '[ "$(jq -n --slurpfile r "$s" --slurpfile t "$tpl" "[\$t[0].permissions | to_entries[] | .key as \$k | .value[] | select(. as \$x | \$r[0].permissions[\$k] | index([\$x]) | not)] | length")" = 0 ]'

group "テンプレートは必要なときだけ変える"
for dir in setup publish; do
  it "Edit under templates/$dir asks, so a human approves every Edit or Write tool call there" \
    'in_layer ask "Edit(/templates/$dir/**)"'
done
it "Edit of the repository settings asks, so the protection itself cannot be loosened in passing" \
  'in_layer ask "Edit(/.claude/settings.json)"'
it "no rule names a path under Write, because Claude Code matches Write only against Edit path rules" \
  '[ "$(jq "[.permissions | .allow[]?, .ask[]?, .deny[]? | select(startswith(\"Write(\"))] | length" "$s")" = 0 ]'
it "the paths start with a single /, which Claude Code reads from the folder the session starts in, so the session must start at the repository root" \
  '[ "$(jq "[.permissions.ask[] | select(startswith(\"Edit(\")) | select(startswith(\"Edit(/\") and (startswith(\"Edit(//\") | not) | not)] | length" "$s")" = 0 ]'
it "no allow or deny rule for Edit or Write covers the templates, so the ask always reaches a human and the change stays possible" '
  hit=""
  while IFS= read -r r; do
    p=${r#*(}; p=${p%)}
    [[ "$r" != *"("* || "$p" == "*" ]] && { hit="$hit $r"; continue; }
    p=${p//\*\*/*}
    [[ "/templates/setup/x" == $p || "templates/setup/x" == $p || "/.claude/settings.json" == $p ]] && hit="$hit $r"
  done < <(jq -r ".permissions.allow[]?, .permissions.deny[]? | select(test(\"^(Edit|Write)(\\\\(|$)\"))" "$s")
  [ -z "$hit" ] || { echo "covers:$hit" >&2; false; }'
it "bypassPermissions mode is disabled, because it would skip every ask, even one set in settings.local.json" \
  '[ "$(jq -r ".permissions.disableBypassPermissionsMode" "$s")" = disable ]'
it "the settings do not set a default mode" '! jq -e ".permissions.defaultMode" "$s" >/dev/null'

group "やらないこと"
it "the rules do not stop shell writes such as sed -i or cat >, which only the no-shell-write hook stops once installed" \
  '[ "$(jq "[.permissions[][]? | strings | select(test(\"templates\") and startswith(\"Bash(\"))] | length" "$s")" = 0 ]'

finish
