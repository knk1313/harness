#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
tpl="$root/templates/setup/settings.json"

in_layer() { jq -e --arg r "$2" ".permissions.$1 | index(\$r) != null" "$tpl" >/dev/null 2>&1; }

group "形と重複"
it "template is valid JSON" 'jq empty "$tpl"'
it "template has exactly the layers allow, ask, and deny" \
  '[ "$(jq -c "[.permissions|keys[]]|sort" "$tpl")" = "[\"allow\",\"ask\",\"deny\"]" ]'
it "template has no key besides permissions" '[ "$(jq -c "keys" "$tpl")" = "[\"permissions\"]" ]'
it "template does not set a default mode" '! jq -e ".permissions.defaultMode" "$tpl" >/dev/null'
it "every rule is a tool name with an optional parenthesized pattern" \
  '[ "$(jq "[.permissions[][]|select(test(\"^[A-Za-z]+(\\\\(.+\\\\))?\$\")|not)]|length" "$tpl")" = 0 ]'
it "no rule appears twice, in one layer or across layers" \
  '[ "$(jq "[.permissions[][]]|length-(unique|length)" "$tpl")" = 0 ]'

group "入れてはいけないルール"
it "ask has no bare npx rule, because ask would override the npx tsc allow" \
  '! in_layer ask "Bash(npx *)" && in_layer allow "Bash(npx tsc *)"'
it "no deny rule hides .env.example" \
  '[ "$(jq "[.permissions.deny[]|select(test(\"example\"))]|length" "$tpl")" = 0 ]'

group "git push"
it "git push asks by default" 'in_layer ask "Bash(git push *)"'
for form in "--force*" "* --force*" "-f*" "* -f*" "--delete*" "* --delete*" "* +*" "* :*" "* main" "* master" "*:main" "*:master"; do
  it "git push $form is denied" 'in_layer deny "Bash(git push $form)"'
done

group "秘密を読む形"
for reader in cat rg; do
  for target in "*.env" "*/.ssh/*" "*/.aws/*" "*.netrc"; do
    it "$reader of $target is denied" 'in_layer deny "Bash($reader $target)"'
  done
done
for secret in "**/.env" "~/.ssh/**" "~/.aws/**" "**/.netrc"; do
  it "Read of $secret is denied" 'in_layer deny "Read($secret)"'
done

group "find の書き込み系"
for form in "* -delete*" "* -exec rm*" "* -execdir*" "* -ok*" "* -okdir*" "* -fprint*" "* -fls*" "* -fprintf*"; do
  it "find $form is denied" 'in_layer deny "Bash(find $form)"'
done
group "許可したコマンドが別のコマンドを動かす・書き出す形"
for form in "--pre*" "* --pre*"; do
  it "rg $form is denied" 'in_layer deny "Bash(rg $form)"'
done
for cmd in "git diff" "git log"; do
  for form in "--output*" "* --output*"; do
    it "$cmd $form is denied" 'in_layer deny "Bash($cmd $form)"'
  done
done
for form in "--no-index*" "* --no-index*"; do
  it "git diff $form is denied" 'in_layer deny "Bash(git diff $form)"'
done
group "git の変更を捨てる形"
for form in -D -d --delete -f --force -m -M; do
  it "git branch $form asks" 'in_layer ask "Bash(git branch $form *)"'
done
for form in "drop" "clear"; do
  it "git stash $form asks" 'in_layer ask "Bash(git stash $form *)"'
done
it "git checkout -- and git checkout . are denied" \
  'in_layer deny "Bash(git checkout -- *)" && in_layer deny "Bash(git checkout .)"'

group "主な決めのルール"
for cmd in sudo eval "sh -c" "bash -c" "chmod 777" "npm publish" nc; do
  it "$cmd is denied" 'in_layer deny "Bash($cmd *)"'
done
for cmd in rm "git reset" "git rebase" "git merge" "git clean" curl bunx "npm install"; do
  it "$cmd asks" 'in_layer ask "Bash($cmd *)"'
done
for cmd in "git status" "git diff" "git log" "git commit" "git stash" "git clone" "npm test"; do
  it "$cmd is allowed" 'in_layer allow "Bash($cmd *)"'
done

finish
