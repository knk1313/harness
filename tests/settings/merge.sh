#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
merge="$root/scripts/setup/merge-settings.sh"
tpl="$root/templates/setup/settings.json"
work=$(tmpdir)
hookscript="$root/templates/setup/hooks/no-shell-write.sh"
hookcmd='bash "$CLAUDE_PROJECT_DIR/.claude/hooks/no-shell-write.sh"'

newrepo() { rm -rf "$work/r"; mkdir -p "$work/r/.claude"; echo "$work/r"; }

group "書き込みなしの実行"
repo=$(newrepo); rm -r "$repo/.claude"
out=$(bash "$merge" "$repo" 2>&1); code=$?
it "without --write, it exits successfully" '[ "$code" = 0 ]'
it "without --write, it creates no file" '[ ! -e "$repo/.claude/settings.json" ]'
it "without --write, it lists every rule to add as + layer rule" 'echo "$out" | grep -q "^+ deny Bash(sudo \*)"'
it "without --write, it lists the hook to add as + hook event matcher command" \
  'echo "$out" | grep -qF "+ hook PreToolUse Bash $hookcmd"'
it "without --write, it lists the hook script to place as + file path" \
  'echo "$out" | grep -qxF "+ file .claude/hooks/no-shell-write.sh"'
it "without --write, it places no hook script" '[ ! -e "$repo/.claude/hooks" ]'

group "--write で書く"
bash "$merge" "$repo" --write >/dev/null 2>&1
it "with --write, it creates settings.json from the template" \
  '[ "$(jq -S "[.permissions, .hooks]" "$repo/.claude/settings.json")" = "$(jq -S "[.permissions, .hooks]" "$tpl")" ]'
it "with --write, it places the hook script the settings point to, same as the template" \
  'cmp -s "$repo/.claude/hooks/no-shell-write.sh" "$hookscript"'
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

group "既存のフックを残す"
repo=$(newrepo)
echo '{"hooks":{"PreToolUse":[{"matcher":"Edit","hooks":[{"type":"command","command":"mine.sh"}]}],"Stop":[{"hooks":[{"type":"command","command":"stop.sh"}]}]}}' > "$repo/.claude/settings.json"
mkdir -p "$repo/.claude/hooks"
echo "# my own version" > "$repo/.claude/hooks/no-shell-write.sh"
out=$(bash "$merge" "$repo")
bash "$merge" "$repo" --write >/dev/null 2>&1
s="$repo/.claude/settings.json"
it "it keeps hooks of other events" '[ "$(jq -r ".hooks.Stop[0].hooks[0].command" "$s")" = "stop.sh" ]'
it "it keeps existing hooks of the same event first and adds its own after" \
  '[ "$(jq -c "[.hooks.PreToolUse[]|.hooks[0].command]" "$s")" = "$(jq -nc --arg c "$hookcmd" "[\"mine.sh\",\$c]")" ]'
bash "$merge" "$repo" --write >/dev/null 2>&1
it "a second --write does not add the hook twice" '[ "$(jq ".hooks.PreToolUse|length" "$s")" = 2 ]'
it "it never overwrites an existing hook script, because it may hold the user's changes" \
  '[ "$(cat "$repo/.claude/hooks/no-shell-write.sh")" = "# my own version" ]'
it "it does not list an existing hook script as a file to place" '! echo "$out" | grep -q "^+ file"'

repo=$(newrepo)
jq -n --arg c "$hookcmd" '{hooks:{PreToolUse:[{matcher:"Bash|Edit",hooks:[{type:"command",command:$c}]}]}}' > "$repo/.claude/settings.json"
it "it does not add the hook when the same command already runs under any matcher" \
  '! bash "$merge" "$repo" | grep -q "^+ hook"'

group "使えない既存の設定とパス"
for shape in '{ broken' '' '[]' '{"permissions":[]}' '{"permissions":{"allow":"x"}}' '{"hooks":[]}' '{"hooks":{"PreToolUse":{}}}'; do
  repo=$(newrepo)
  printf '%s' "$shape" > "$repo/.claude/settings.json"
  bash "$merge" "$repo" --write >/dev/null 2>&1; code=$?
  it "it fails on an unusable existing file [$shape]" '[ "$code" != 0 ]'
  it "it leaves an unusable existing file untouched [$shape]" '[ "$(cat "$repo/.claude/settings.json")" = "$shape" ]'
done

bash "$merge" "$work/missing" >/dev/null 2>&1; code=$?
it "it fails when the repository path does not exist" '[ "$code" != 0 ]'

finish
