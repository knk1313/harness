#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
merge="$root/scripts/setup/merge-settings.sh"
tpl="$root/templates/setup/settings.json"
work=$(tmpdir)

newrepo() { rm -rf "$work/r"; mkdir -p "$work/r/.claude"; echo "$work/r"; }

group "書き込みなしの実行"
repo=$(newrepo); rm -r "$repo/.claude"
out=$(bash "$merge" "$repo" 2>&1); code=$?
it "without --write, it exits successfully" '[ "$code" = 0 ]'
it "without --write, it creates no file" '[ ! -e "$repo/.claude/settings.json" ]'
it "without --write, it lists every rule to add as + layer rule" 'echo "$out" | grep -q "^+ deny Bash(sudo \*)"'
it "without --write, it lists a sandbox value to add as + sandbox key value" 'echo "$out" | grep -qxF "+ sandbox enabled true"'
it "without --write, it lists each sandbox list entry on its own line" 'echo "$out" | grep -qxF "+ sandbox excludedCommands git switch *"'

group "--write で書く"
bash "$merge" "$repo" --write >/dev/null 2>&1
it "with --write, it creates settings.json from the template" \
  '[ "$(jq -S "[.permissions, .sandbox]" "$repo/.claude/settings.json")" = "$(jq -S "[.permissions, .sandbox]" "$tpl")" ]'
before=$(cat "$repo/.claude/settings.json")
bash "$merge" "$repo" --write >/dev/null 2>&1
it "a second --write leaves the file unchanged" '[ "$(cat "$repo/.claude/settings.json")" = "$before" ]'
it "after --write, the list of rules to add is empty" '[ -z "$(bash "$merge" "$repo")" ]'

group "既存の設定を残す"
repo=$(newrepo)
echo '{"model":"opus","env":{"A":"1"},"permissions":{"allow":["Bash(make *)"],"deny":["Bash(sudo *)","Bash(custom *)"],"defaultMode":"acceptEdits"}}' > "$repo/.claude/settings.json"
bash "$merge" "$repo" --write >/dev/null 2>&1
s="$repo/.claude/settings.json"
it "it keeps existing rules" 'jq -e ".permissions.allow|index(\"Bash(make *)\")" "$s" >/dev/null && jq -e ".permissions.deny|index(\"Bash(custom *)\")" "$s" >/dev/null'
it "it keeps settings outside the three layers" '[ "$(jq -c "[.model,.env.A,.permissions.defaultMode]" "$s")" = "[\"opus\",\"1\",\"acceptEdits\"]" ]'
it "it does not duplicate a rule that already exists" '[ "$(jq "[.permissions.deny[]|select(.==\"Bash(sudo *)\")]|length" "$s")" = 1 ]'
it "it puts existing rules before added ones" '[ "$(jq -r ".permissions.deny[0]" "$s")" = "Bash(sudo *)" ]'
it "it adds the template rules" 'jq -e ".permissions.ask|index(\"Bash(rm *)\")" "$s" >/dev/null'

group "既存の sandbox を残す"
repo=$(newrepo)
echo '{"sandbox":{"enabled":false,"excludedCommands":["docker *","gh *"],"filesystem":{"denyWrite":["./vendor"]}}}' > "$repo/.claude/settings.json"
out=$(bash "$merge" "$repo")
bash "$merge" "$repo" --write >/dev/null 2>&1
s="$repo/.claude/settings.json"
it "it keeps a sandbox value the user set, even one that turns the sandbox off, because the user chose it" '[ "$(jq ".sandbox.enabled" "$s")" = false ]'
it "it does not list a sandbox value the user already set" '! echo "$out" | grep -q "^+ sandbox enabled "'
it "it lists a kept user value that differs from the template as = sandbox key value, so the human approving the list sees the sandbox stays off" \
  'echo "$out" | grep -qxF "= sandbox enabled false (kept; template: true)"'
it "it adds the sandbox values the user did not set" '[ "$(jq ".sandbox.allowUnsandboxedCommands" "$s")" = false ]'
it "it keeps existing list entries first, adds the template entries after, and does not duplicate them" \
  '[ "$(jq -c ".sandbox.excludedCommands[0:2]" "$s")" = "[\"docker *\",\"gh *\"]" ] && [ "$(jq "[.sandbox.excludedCommands[]|select(.==\"gh *\")]|length" "$s")" = 1 ]'
it "it keeps sandbox keys the template does not have" '[ "$(jq -c ".sandbox.filesystem.denyWrite" "$s")" = "[\"./vendor\"]" ]'
it "it does not list a list entry that already exists" '! echo "$out" | grep -qxF "+ sandbox excludedCommands gh *"'

group "テンプレートから外したルールを消す"
retired="$root/templates/setup/retired.json"
it "the retired list is valid JSON with only permission layers" \
  '[ "$(jq -c "[keys[]], [.permissions|keys[]|select(IN(\"allow\",\"ask\",\"deny\")|not)]" "$retired" | tr -d "\n")" = "[\"permissions\"][]" ]'
it "no retired rule is still in the template layer it was retired from, so merging never removes what it adds" \
  '[ "$(jq -n --slurpfile r "$retired" --slurpfile t "$tpl" "[\$r[0].permissions | to_entries[] | .key as \$k | .value[] | select(. as \$x | \$t[0].permissions[\$k] | index([\$x]))] | length")" = 0 ]'
for entry in "ask Bash(pnpm *)" "ask Bash(yarn *)" "ask Bash(curl *)" "ask Bash(kill *)" "ask Bash(export *)" "allow Bash(git pull *)" "allow Bash(git fetch *)" \
  "deny Bash(*/python3 -c *)" "deny Bash(bash -lc *)" "deny Bash(cat *.env.local)" "deny Bash(osascript *)" "deny Bash(git diff --no-index*)" "deny Bash(git push * :*)"; do
  it "the retired list holds $entry, which an older template added" \
    'jq -e --arg l "${entry%% *}" --arg r "${entry#* }" ".permissions[\$l] | index([\$r]) != null" "$retired" >/dev/null'
done
repo=$(newrepo)
echo '{"permissions":{"ask":["Bash(pnpm *)","Bash(yarn *)","Bash(custom *)"],"allow":["Bash(pnpm *)","Bash(git pull *)"]}}' > "$repo/.claude/settings.json"
out=$(bash "$merge" "$repo")
it "without --write, it lists each retired rule it will remove as - layer rule" \
  'echo "$out" | grep -qxF -- "- ask Bash(pnpm *)" && echo "$out" | grep -qxF -- "- allow Bash(git pull *)"'
bash "$merge" "$repo" --write >/dev/null 2>&1
s="$repo/.claude/settings.json"
it "with --write, it removes retired rules from their layer, so pnpm test is no longer asked and git pull is no longer allowed" \
  '! jq -e ".permissions.ask | index(\"Bash(pnpm *)\") or index(\"Bash(yarn *)\")" "$s" >/dev/null && ! jq -e ".permissions.allow | index(\"Bash(git pull *)\")" "$s" >/dev/null'
it "it keeps the user's own rules" 'jq -e ".permissions.ask | index(\"Bash(custom *)\")" "$s" >/dev/null'
it "it removes a retired rule only from the layer it was retired from" 'jq -e ".permissions.allow | index(\"Bash(pnpm *)\")" "$s" >/dev/null'
it "after --write, the list of changes is empty" '[ -z "$(bash "$merge" "$repo")" ]'

group "使えない既存の設定とパス"
for shape in '{ broken' '' '[]' '{"permissions":[]}' '{"permissions":{"allow":"x"}}' '{"sandbox":[]}' '{"sandbox":{"enabled":"yes"}}' '{"sandbox":{"excludedCommands":"gh *"}}'; do
  repo=$(newrepo)
  printf '%s' "$shape" > "$repo/.claude/settings.json"
  bash "$merge" "$repo" --write >/dev/null 2>&1; code=$?
  it "it fails on an unusable existing file [$shape]" '[ "$code" != 0 ]'
  it "it leaves an unusable existing file untouched [$shape]" '[ "$(cat "$repo/.claude/settings.json")" = "$shape" ]'
done

bash "$merge" "$work/missing" >/dev/null 2>&1; code=$?
it "it fails when the repository path does not exist" '[ "$code" != 0 ]'

finish
