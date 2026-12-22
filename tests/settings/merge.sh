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
it "it adds the template rules" 'jq -e ".permissions.ask|index(\"Bash(ssh *)\")" "$s" >/dev/null'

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
for entry in "ask Bash(rm *)" "ask Bash(git push *)" "ask Bash(gh *)" "ask Bash(npm install *)" "ask Bash(pnpm *)" "ask Bash(yarn *)" "ask Bash(curl *)" "ask Bash(kill *)" "ask Bash(export *)" "allow Bash(git pull *)" "allow Bash(git fetch *)" \
  "ask Bash(bun test *--preload*)" "deny Bash(*/python3 -c *)" "deny Bash(bash -lc *)" "deny Bash(cat *.env.local)" "deny Bash(osascript *)" "deny Bash(git diff --no-index*)" "deny Bash(git push * :*)"; do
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

repo=$(newrepo)
jq --slurpfile r "$retired" '.permissions |= with_entries(.value += ($r[0].permissions[.key] // []))' "$tpl" > "$repo/.claude/settings.json"
bash "$merge" "$repo" --write >/dev/null 2>&1
it "a repository that still holds every retired rule ends with exactly the rules of the current one, so running setup again is enough to loosen it" \
  '[ "$(jq -Sc ".permissions | map_values(sort)" "$repo/.claude/settings.json")" = "$(jq -Sc ".permissions | map_values(sort)" "$tpl")" ]'

group "外すルールを利用者が選んで残す"
repo=$(newrepo)
echo '{"permissions":{"ask":["Bash(curl *)","Bash(kill *)"],"deny":["Bash(cat *.env.local)"]}}' > "$repo/.claude/settings.json"
out=$(bash "$merge" "$repo" --keep "ask Bash(curl *)" --keep "deny Bash(cat *.env.local)")
it "with --keep, it does not list the kept rule as - layer rule" \
  '! echo "$out" | grep -qxF -- "- ask Bash(curl *)" && ! echo "$out" | grep -qxF -- "- deny Bash(cat *.env.local)"'
it "with --keep, it still lists the retired rules the user did not keep" 'echo "$out" | grep -qxF -- "- ask Bash(kill *)"'
bash "$merge" "$repo" --keep "ask Bash(curl *)" --write --keep "deny Bash(cat *.env.local)" >/dev/null 2>&1
s="$repo/.claude/settings.json"
it "with --write and --keep in any order, it keeps each named rule in its layer and removes the rest" \
  'jq -e ".permissions.ask | index(\"Bash(curl *)\")" "$s" >/dev/null && jq -e ".permissions.deny | index(\"Bash(cat *.env.local)\")" "$s" >/dev/null && ! jq -e ".permissions.ask | index(\"Bash(kill *)\")" "$s" >/dev/null'
it "a kept rule is not remembered, so a later run without --keep lists it again for the human to decide" \
  'bash "$merge" "$repo" | grep -qxF -- "- ask Bash(curl *)"'
bash "$merge" "$repo" --keep "ask" >/dev/null 2>&1; code=$?
it "it fails on a --keep value that is not a layer and a rule" '[ "$code" != 0 ]'
bash "$merge" "$repo" --keep >/dev/null 2>&1; code=$?
it "it fails on --keep without a value" '[ "$code" != 0 ]'
bash "$merge" "$repo" --bogus >/dev/null 2>&1; code=$?
it "it fails on an unknown option instead of ignoring it" '[ "$code" != 0 ]'
repo=$(newrepo)
echo '{"permissions":{"ask":["Bash(curl *)"]}}' > "$repo/.claude/settings.json"
before=$(cat "$repo/.claude/settings.json")
for bad in "ask  Bash(curl *)" "allow Bash(curl *)" "ask Bash(curl*)" "ask Bash(wget *)" "ask Bash(mine *)"; do
  bash "$merge" "$repo" --write --keep "$bad" >/dev/null 2>&1; code=$?
  it "it fails and writes nothing on a --keep that names no rule it would remove [$bad], so a typo cannot delete the rule the user meant to keep" \
    '[ "$code" != 0 ] && [ "$(cat "$repo/.claude/settings.json")" = "$before" ]'
done

group "パスと権限"
repo=$(newrepo)
echo '{"permissions":{"ask":["Bash(curl *)"]}}' > "$repo/.claude/settings.json"
out=$(cd "$repo" && bash "$merge" --keep "ask Bash(curl *)" 2>&1); code=$?
it "it reads the current folder as the repository when the first argument is an option" \
  '[ "$code" = 0 ] && ! echo "$out" | grep -qxF -- "- ask Bash(curl *)"'
chmod 644 "$repo/.claude/settings.json"
bash "$merge" "$repo" --write >/dev/null 2>&1
it "with --write, it keeps the mode of the existing settings file" '[ "$(ls -l "$repo/.claude/settings.json" | cut -c1-10)" = "-rw-r--r--" ]'
repo=$(newrepo)
(umask 022; bash "$merge" "$repo" --write >/dev/null 2>&1)
it "with --write, a new settings file gets the mode the umask gives, not the 0600 of a temporary file" '[ "$(ls -l "$repo/.claude/settings.json" | cut -c1-10)" = "-rw-r--r--" ]'

group "使えない既存の設定とパス"
for shape in '{ broken' '' '[]' '{"permissions":[]}' '{"permissions":{"allow":"x"}}' '{"sandbox":[]}' '{"sandbox":{"enabled":"yes"}}' '{"sandbox":{"excludedCommands":"gh *"}}'; do
  repo=$(newrepo)
  printf '%s' "$shape" > "$repo/.claude/settings.json"
  bash "$merge" "$repo" --write >/dev/null 2>&1; code=$?
  it "it fails on an unusable existing file [$shape]" '[ "$code" != 0 ]'
  it "it leaves an unusable existing file untouched [$shape]" '[ "$(cat "$repo/.claude/settings.json")" = "$shape" ]'
done

plug=$(tmpdir)
mkdir -p "$plug/scripts/setup" "$plug/templates/setup"
cp "$merge" "$plug/scripts/setup/"
cp "$tpl" "$plug/templates/setup/"
repo=$(newrepo)
echo '{}' > "$repo/.claude/settings.json"
err=$(bash "$plug/scripts/setup/merge-settings.sh" "$repo" 2>&1 >/dev/null); code=$?
it "when the plugin lacks retired.json, it fails and names that file, not the user's settings" \
  '[ "$code" != 0 ] && echo "$err" | grep -q "retired.json" && ! echo "$err" | grep -q "$repo"'
for shape in '{ broken' '[]' '{"permissions":[]}' '{"permissions":{"ask":"Bash(x)"}}' '{"permissions":{"ask":[1]}}'; do
  printf '%s' "$shape" > "$plug/templates/setup/retired.json"
  err=$(bash "$plug/scripts/setup/merge-settings.sh" "$repo" 2>&1 >/dev/null); code=$?
  it "when the plugin's retired.json has the wrong shape [$shape], it fails and names that file, not the user's settings" \
    '[ "$code" != 0 ] && echo "$err" | grep -q "retired.json" && ! echo "$err" | grep -q "$repo"'
done

bash "$merge" "$work/missing" >/dev/null 2>&1; code=$?
it "it fails when the repository path does not exist" '[ "$code" != 0 ]'

finish
