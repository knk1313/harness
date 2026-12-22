#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
s="$root/.claude/settings.json"
tpl="$root/templates/setup/settings.json"

in_layer() { jq -e --arg r "$2" ".permissions.$1 | index(\$r) != null" "$s" >/dev/null 2>&1; }

group "harness 自身の設定"
it "the repository settings are valid JSON" 'jq empty "$s"'
it "the repository settings are tracked by git, so the protection travels with the repository" \
  '(cd "$root" && git ls-files --error-unmatch .claude/settings.json >/dev/null 2>&1)'
own_asks='["Edit(/templates/**)","Edit(/.claude/settings.json)"]'
it "the repository rules are exactly the template rules plus its own Edit asks, so the Git section of AGENTS.md is true here and a rule the template drops cannot linger" \
  'jq -en --slurpfile r "$s" --slurpfile t "$tpl" --argjson own "$own_asks" "
    (\$r[0].permissions | del(.disableBypassPermissionsMode) | map_values(sort))
    == (\$t[0].permissions | .ask += \$own | map_values(sort))" >/dev/null'
it "the repository sandbox is exactly the template sandbox plus failing where it cannot start and denying writes to templates/ after any template write denies, so it follows every template change" \
  'jq -en --slurpfile r "$s" --slurpfile t "$tpl" "
    \$r[0].sandbox == (\$t[0].sandbox
      | .failIfUnavailable = true
      | .filesystem.denyWrite = ((.filesystem.denyWrite // []) + [\"./templates\"]))" >/dev/null'

group "テンプレートは必要なときだけ変える"
it "Edit anywhere under templates/ asks, so a folder added later is covered too and a human approves every Edit or Write tool call there" \
  'in_layer ask "Edit(/templates/**)"'
it "Edit of the repository settings asks, so the protection itself cannot be loosened in passing" \
  'in_layer ask "Edit(/.claude/settings.json)"'
it "no rule names a path under Write, because Claude Code matches Write only against Edit path rules" \
  '[ "$(jq "[.permissions | .allow[]?, .ask[]?, .deny[]? | select(startswith(\"Write(\"))] | length" "$s")" = 0 ]'
it "the paths start with a single /, which Claude Code reads from the folder the session starts in, so the session must start at the repository root" \
  '[ "$(jq "[.permissions.ask[] | select(startswith(\"Edit(\")) | select(startswith(\"Edit(/\") and (startswith(\"Edit(//\") | not) | not)] | length" "$s")" = 0 ]'
it "no allow or deny rule for Edit or Write covers any protected path in any spelling, so the ask always reaches a human and the change stays possible" '
  hit=""
  while IFS= read -r r; do
    p=${r#*(}; p=${p%)}
    [[ "$r" != *"("* || "$p" == "*" ]] && { hit="$hit $r"; continue; }
    p=${p#.}; p=${p#/}; p=${p//\*\*/*}
    for path in templates/setup/x templates/publish/x templates/new/x .claude/settings.json; do
      [[ "$path" == $p ]] && hit="$hit $r"
    done
  done < <(jq -r ".permissions.allow[]?, .permissions.deny[]? | select(test(\"^(Edit|Write)(\\\\(|$)\"))" "$s")
  [ -z "$hit" ] || { echo "covers:$hit" >&2; false; }'
it "bypassPermissions mode is disabled, because it would skip every ask, even one set in settings.local.json" \
  '[ "$(jq -r ".permissions.disableBypassPermissionsMode" "$s")" = disable ]'
it "the settings do not set a default mode" '! jq -e ".permissions.defaultMode" "$s" >/dev/null'

group "シェルからの書き込みは sandbox が止める"
sb() { jq -c ".sandbox$1" "$s"; }
it "the sandbox is enabled, so no Bash command or child process can write where it denies" '[ "$(sb .enabled)" = true ]'
it "the sandbox denies writes to all of templates/, because ask rules do not reach the sandbox and only a deny stops sed -i or cat > there" \
  '[ "$(jq "[.sandbox.filesystem.denyWrite[]? | select(. == \"./templates\")] | length" "$s")" = 1 ]'
it "it does not list .claude/settings.json, because Claude Code already keeps .claude settings unwritable inside the sandbox" \
  '[ "$(jq "[.sandbox.filesystem.denyWrite[]? | select(test(\"settings\"))] | length" "$s")" = 0 ]'
it "Claude Code exits at startup where the sandbox cannot start, so the templates never become writable from the shell in silence" \
  '[ "$(sb .failIfUnavailable)" = true ]'
it "commands cannot retry outside the sandbox, so getting around the deny needs a human at the ! prompt" \
  '[ "$(sb .allowUnsandboxedCommands)" = false ]'
it "sandboxed commands are not auto-allowed, so the permission rules keep deciding" '[ "$(sb .autoAllowBashIfSandboxed)" = null ]'

group "外の中身が入る入口"
for cmd in "git fetch" "git pull"; do
  it "$cmd is never allowed, because it runs outside the sandbox and brings in content from any remote, not just a reviewed one, so a human or the auto mode classifier has to see it" \
    '! in_layer allow "Bash($cmd *)"'
done

group "やらないこと"
it "no Bash rule names templates, because the sandbox stops shell writes whatever the command looks like" \
  '[ "$(jq "[.permissions[][]? | strings | select(test(\"templates\") and startswith(\"Bash(\"))] | length" "$s")" = 0 ]'
it "the excluded git commands can still move templates/ to another local commit (git switch, git checkout <branch> without --), which is accepted because that content is already in the repository's history" \
  'jq -e ".sandbox.excludedCommands | index([\"git switch *\"]) != null" "$s" >/dev/null'

finish
