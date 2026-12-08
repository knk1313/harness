#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
tpl="$root/templates/setup/settings.json"

in_layer() { jq -e --arg r "$2" ".permissions.$1 | index(\$r) != null" "$tpl" >/dev/null 2>&1; }
matched() {
  local q
  while IFS= read -r q; do
    [[ "$1" == $q ]] && return 0
    [[ "$q" == *" *" && "${q% \*}" != *"*"* && "$1" == "${q% \*}" ]] && return 0
  done < <(jq -r --arg l "${2:-}" '.permissions | to_entries[] | select($l == "" or .key == $l) | .value[] | select(startswith("Bash(")) | .[5:-1]' "$tpl")
  return 1
}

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
group "別名・別の書き方のインタープリタ"
for form in "python3 -c *" "perl -e *" "ruby -e *" "bun -e *" "node --eval *" "node -p *" "node --print *" "zsh -c *" "sh -lc *" "bash -lc *" "zsh -lc *" "*/python -c *" "*/python3 -c *" "*/node -e *" "*/node --eval *" "*/sh -c *" "*/bash -c *" "*/zsh -c *"; do
  it "$form is denied" 'in_layer deny "Bash($form)"'
done
it "env is denied, so env python -c cannot wrap an interpreter" 'in_layer deny "Bash(env *)"'

group "名前の違う秘密のファイル"
for name in .env.local .env.production .env.development .env.test .env.staging secrets.json; do
  it "Read of $name is denied" 'in_layer deny "Read(**/$name)"'
  for reader in cat rg; do
    it "$reader of $name is denied" 'in_layer deny "Bash($reader *$name)"'
  done
done
it "no deny rule uses a wildcard that would hide .env.example" \
  '[ "$(jq "[.permissions.deny[]|select(test(\"\\\\.env\\\\.\\\\*|\\\\.env\\\\*\"))]|length" "$tpl")" = 0 ]'

group "git の変更を捨てる形"
for form in -D -d --delete -f --force -m -M; do
  it "git branch $form asks" 'in_layer ask "Bash(git branch $form *)"'
done
for form in "drop" "clear"; do
  it "git stash $form asks" 'in_layer ask "Bash(git stash $form *)"'
done
it "git checkout -- and git checkout . are denied" \
  'in_layer deny "Bash(git checkout -- *)" && in_layer deny "Bash(git checkout .)"'

group "テストと lint を確認なしで通す"
it "no allow rule is shadowed by an ask or deny rule, because Claude Code checks deny and ask before allow" '
  shadowed=""
  while IFS= read -r a; do
    while IFS= read -r q; do
      [[ "$a" == $q ]] && shadowed="$shadowed [$a < $q]"
    done < <(jq -r ".permissions.ask[], .permissions.deny[] | select(startswith(\"Bash(\")) | .[5:-1]" "$tpl")
  done < <(jq -r ".permissions.allow[] | select(startswith(\"Bash(\")) | .[5:-1]" "$tpl")
  [ -z "$shadowed" ] || { echo "shadowed:$shadowed" >&2; false; }'
it "the bash-glob helpers read rules as Claude Code does only because no Bash rule uses [ or ?" \
  '[ "$(jq "[.permissions[][] | select(startswith(\"Bash(\")) | select(test(\"[\\\\[?]\"))] | length" "$tpl")" = 0 ]'
for cmd in "pnpm test" "pnpm run" "pnpm lint" "yarn test" "yarn lint" "bun test"; do
  it "$cmd is allowed" 'in_layer allow "Bash($cmd *)"'
done
for cmd in "pnpm test" "bun test" "yarn lint"; do
  it "bare $cmd is allowed, because a trailing space-star also matches the bare command" 'matched "$cmd" allow && ! matched "$cmd" ask'
done
it "yarn run is not allowed, because yarn run node -e runs any code past the node -e deny" \
  '! in_layer allow "Bash(yarn run *)" && ! matched "yarn run node -e x" allow'
it "bun run is not allowed, because it runs any file and not only package scripts" '! in_layer allow "Bash(bun run *)"'
it "bun test --preload asks, because it runs any file before the tests" 'matched "bun test --preload ./x.ts" ask'
it "pnpm lint and yarn test may run a binary of that name when no script has it; the template accepts this, as it accepts that tests run project code" \
  'matched "pnpm lint" allow && matched "yarn test" allow'
for cmd in "pnpm install" "pnpm i" "pnpm add" "pnpm dlx" "pnpm exec" "pnpm create" "pnpm update" "pnpm up" "pnpm remove" "pnpm env" "pnpm self-update" \
  "yarn install" "yarn add" "yarn dlx" "yarn exec" "yarn create" "yarn up" "yarn upgrade" "yarn remove" "yarn set" "yarn plugin" "yarn global"; do
  it "$cmd asks, because it fetches, changes, or runs packages" 'in_layer ask "Bash($cmd *)"'
done
it "bare yarn asks, because it installs and no subcommand rule covers it" 'in_layer ask "Bash(yarn)"'
it "bare pnpm install asks through the trailing space-star rule" 'matched "pnpm install" ask'
for cmd in "pnpm publish" "yarn publish" "yarn npm publish"; do
  it "$cmd is denied like npm publish" 'in_layer deny "Bash($cmd *)"'
done

group "ルールが止めないと決めたこと（ルールは普段の書き方だけを覆う）"
it "git -C . push matches no rule, so it falls back to the default prompt instead of being denied" '! matched "git -C . push"'
for c in "head .env" "less .env" "tail ~/.ssh/id_rsa"; do
  it "$c matches no rule, because Bash rules cannot list every reader and the Read denies are not a secrets boundary" '! matched "$c"'
done
for c in "deno eval x" "php -r x" "lua -e x" "python3.12 -c x"; do
  it "$c matches no rule, because only the listed interpreters and spellings are denied" '! matched "$c"'
done
while IFS= read -r rule; do
  it "the denied interpreter form $rule is also denied by absolute path" 'in_layer deny "Bash(*/$rule)"'
done < <(jq -r '.permissions.deny[] | select(test("^Bash\\((python3?|node|perl|ruby|bun|sh|bash|zsh) -")) | .[5:-1]' "$tpl")
it "template sets no sandbox, so nothing stops reads at the OS level" '! jq -e ".sandbox" "$tpl" >/dev/null'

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
