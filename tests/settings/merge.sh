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

group "--write で書く"
bash "$merge" "$repo" --write >/dev/null 2>&1
it "with --write, it creates settings.json from the template" \
  '[ "$(jq -S .permissions "$repo/.claude/settings.json")" = "$(jq -S .permissions "$tpl")" ]'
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

group "テンプレートから外したルールを消す"
retired="$root/templates/setup/retired.json"
it "the retired list names pnpm * and yarn * in ask, which once shadowed the test allows" \
  'jq -e ".permissions.ask | index(\"Bash(pnpm *)\") and index(\"Bash(yarn *)\")" "$retired" >/dev/null'
it "no retired rule is still in the template, so merging never removes what it adds" \
  '[ "$(jq -n --slurpfile r "$retired" --slurpfile t "$tpl" "[\$r[0].permissions | to_entries[] | .key as \$k | .value[] | select(. as \$x | \$t[0].permissions[\$k] | index([\$x]))] | length")" = 0 ]'
repo=$(newrepo)
echo '{"permissions":{"ask":["Bash(pnpm *)","Bash(yarn *)","Bash(custom *)"],"allow":["Bash(pnpm *)"]}}' > "$repo/.claude/settings.json"
out=$(bash "$merge" "$repo")
it "without --write, it lists each retired rule it will remove as - layer rule" \
  'echo "$out" | grep -qxF -- "- ask Bash(pnpm *)" && echo "$out" | grep -qxF -- "- ask Bash(yarn *)"'
bash "$merge" "$repo" --write >/dev/null 2>&1
s="$repo/.claude/settings.json"
it "with --write, it removes retired rules from their layer, so pnpm test is no longer asked" \
  '! jq -e ".permissions.ask | index(\"Bash(pnpm *)\") or index(\"Bash(yarn *)\")" "$s" >/dev/null'
it "it keeps the user's own rules in ask" 'jq -e ".permissions.ask | index(\"Bash(custom *)\")" "$s" >/dev/null'
it "it removes a retired rule only from the layer it was retired from" 'jq -e ".permissions.allow | index(\"Bash(pnpm *)\")" "$s" >/dev/null'
it "after --write, the list of changes is empty" '[ -z "$(bash "$merge" "$repo")" ]'

group "使えない既存の設定とパス"
for shape in '{ broken' '' '[]' '{"permissions":[]}' '{"permissions":{"allow":"x"}}'; do
  repo=$(newrepo)
  printf '%s' "$shape" > "$repo/.claude/settings.json"
  bash "$merge" "$repo" --write >/dev/null 2>&1; code=$?
  it "it fails on an unusable existing file [$shape]" '[ "$code" != 0 ]'
  it "it leaves an unusable existing file untouched [$shape]" '[ "$(cat "$repo/.claude/settings.json")" = "$shape" ]'
done

bash "$merge" "$work/missing" >/dev/null 2>&1; code=$?
it "it fails when the repository path does not exist" '[ "$code" != 0 ]'

finish
