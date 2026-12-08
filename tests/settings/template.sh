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
it "template has no key besides permissions and sandbox" '[ "$(jq -c "keys" "$tpl")" = "[\"permissions\",\"sandbox\"]" ]'
it "template does not set a default mode" '! jq -e ".permissions.defaultMode" "$tpl" >/dev/null'
it "every rule is a tool name with an optional parenthesized pattern" \
  '[ "$(jq "[.permissions[][]|select(test(\"^[A-Za-z]+(\\\\(.+\\\\))?\$\")|not)]|length" "$tpl")" = 0 ]'
it "no rule appears twice, in one layer or across layers" \
  '[ "$(jq "[.permissions[][]]|length-(unique|length)" "$tpl")" = 0 ]'

group "入れてはいけないルール"
it "ask has no bare npx rule, because ask would override the npx tsc allow" \
  '! in_layer ask "Bash(npx *)" && in_layer allow "Bash(npx tsc *)"'
it "export is in no layer, because each Bash call starts a new shell and an exported variable does not reach the next one" \
  '[ "$(jq "[.permissions[][]|strings|select(. == \"Bash(export *)\")]|length" "$tpl")" = 0 ]'

group "git push"
it "git push asks by default" 'in_layer ask "Bash(git push *)"'
for form in "--force*" "* --force*" "-f*" "* -f*" "--delete*" "* --delete*" "* +*" "* main" "* master" "*:main" "*:master"; do
  it "git push $form is denied" 'in_layer deny "Bash(git push $form)"'
done
it "git push * :** denies deleting a remote branch with an empty source (git push origin :feature), while git push origin HEAD:feature still asks" \
  'in_layer deny "Bash(git push * :**)"'
it "no rule ends with :*, because Claude Code reads a trailing :* as a literal prefix and never expands the * before it" \
  '[ "$(jq "[.permissions[][]|strings|select(endswith(\":*)\"))]|length" "$tpl")" = 0 ]'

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
  it "git diff $form is not listed, because cat already reads outside the repository and the sandbox read denies keep secrets out of every reader" \
    '! in_layer deny "Bash(git diff $form)"'
done
group "インタープリタ"
for form in "python -c *" "python3 -c *" "node -e *" "perl -e *" "ruby -e *" "sh -c *" "bash -c *" "zsh -c *" "eval *" "env *"; do
  it "$form is denied in its usual spelling, so native Windows without the sandbox still stops the common case" 'in_layer deny "Bash($form)"'
done
for form in "bun -e *" "node --eval *" "node -p *" "node --print *" "sh -lc *" "bash -lc *" "zsh -lc *" "*/python -c *" "*/python3 -c *" "*/node -e *" "*/node --eval *" "*/sh -c *" "*/bash -c *" "*/zsh -c *"; do
  it "$form is not listed, because chasing other spellings never ends and the sandbox confines whatever they run" '! in_layer deny "Bash($form)"'
done

group "名前の違う秘密のファイル"
for name in .env.local .env.production .env.development .env.test .env.staging secrets.json; do
  it "Read of $name is denied, because the sandbox does not cover the Read tool" 'in_layer deny "Read(**/$name)"'
  for reader in cat rg; do
    it "$reader of $name is not listed, because inside the sandbox the Read deny rules and the .env* read deny stop every reader" '! in_layer deny "Bash($reader *$name)"'
  done
done
it "no permission rule uses a wildcard that would hide .env.example from the tools, because rules cannot allow inside a deny" \
  '[ "$(jq "[.permissions[][]|strings|select(test(\"\\\\.env\\\\.\\\\*|\\\\.env\\\\*\"))]|length" "$tpl")" = 0 ]'

group "sandbox が受け持つので書かないルール"
for rule in "Bash(kill *)" "Bash(killall *)" "Bash(pkill *)" "Bash(open *)" "Bash(osascript *)"; do
  it "$rule is in no layer, because the sandbox only lets a command signal its own processes and blocks opening apps and Apple Events" \
    '[ "$(jq --arg r "$rule" "[.permissions[][]|strings|select(. == \$r)]|length" "$tpl")" = 0 ]'
done
for cmd in curl wget; do
  it "$cmd is allowed, because the sandbox decides which hosts it reaches (on native Windows it runs unchecked)" \
    'in_layer allow "Bash($cmd *)" && ! in_layer ask "Bash($cmd *)"'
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
it "git checkout <rev> -- <path> is denied, because it discards uncommitted changes without a prompt and runs outside the sandbox" \
  'in_layer deny "Bash(git checkout * -- *)"'

group "外の中身が入る入口"
for cmd in "git fetch" "git pull"; do
  it "$cmd asks, because it runs outside the sandbox and can bring any remote's content into files the sandbox protects, such as .claude/settings.json" \
    'in_layer ask "Bash($cmd *)" && ! in_layer allow "Bash($cmd *)"'
done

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
  '[ "$(jq "[.permissions[][] | strings | select(startswith(\"Bash(\")) | select(test(\"[\\\\[?]\"))] | length" "$tpl")" = 0 ]'
for cmd in "pnpm test" "pnpm run" "pnpm lint" "yarn test" "yarn lint" "bun test"; do
  it "$cmd is allowed, because tests and lint run inside the sandbox" 'in_layer allow "Bash($cmd *)"'
done
for cmd in "pnpm test" "bun test" "yarn lint"; do
  it "bare $cmd is allowed, because a trailing space-star also matches the bare command" 'matched "$cmd" allow && ! matched "$cmd" ask'
done
it "yarn run is not allowed, because yarn run node -e runs any code past the node -e deny" \
  '! in_layer allow "Bash(yarn run *)" && ! matched "yarn run node -e x" allow'
it "bun run is not allowed, because it runs any file and not only package scripts" '! in_layer allow "Bash(bun run *)"'
for c in "bun test --preload ./x.ts" "bun test -r ./x.ts" "bun test --import ./x.ts" "bun test ./any.ts"; do
  it "$c is allowed without asking, because bun test runs any file it is given, so stopping one flag that loads a file stops nothing, and the sandbox confines what runs" \
    'matched "$c" allow && ! matched "$c" ask'
done
it "pnpm lint and yarn test may run a binary of that name when no script has it; the template accepts this, as it accepts that tests run project code" \
  'matched "pnpm lint" allow && matched "yarn test" allow'
for cmd in "pnpm install" "pnpm i" "pnpm add" "pnpm dlx" "pnpm exec" "pnpm create" "pnpm update" "pnpm up" "pnpm remove" "pnpm env" "pnpm self-update" \
  "yarn install" "yarn add" "yarn dlx" "yarn exec" "yarn create" "yarn up" "yarn upgrade" "yarn remove" "yarn set" "yarn plugin" "yarn global"; do
  it "$cmd asks, because it fetches, changes, or runs packages" 'in_layer ask "Bash($cmd *)"'
done
it "bare yarn asks, because it installs and no subcommand rule covers it" 'in_layer ask "Bash(yarn)"'
it "bare pnpm install asks through the trailing space-star rule" 'matched "pnpm install" ask'
for c in "pnpx x" "pnpm rm x" "pnpm uninstall x" "pnpm upgrade" "yarn --immutable" "yarn upgrade-interactive" "yarn workspace a add b"; do
  it "$c matches no rule and falls back to the default prompt, because chasing aliases never ends and the sandbox confines what it runs" '! matched "$c"'
done
for cmd in "pnpm publish" "yarn publish" "yarn npm publish" "bun publish"; do
  it "$cmd is denied like npm publish" 'in_layer deny "Bash($cmd *)"'
done

group "ルールが止めないと決めたこと（ルールは普段の書き方だけを覆い、残りは sandbox が受け持つ）"
it "git -C . push matches no rule, so it falls back to the default prompt instead of being denied" '! matched "git -C . push"'
for c in "head .env" "less .env" "tail ~/.ssh/id_rsa"; do
  it "$c matches no rule, because the sandbox read denies stop every reader and Bash rules cannot list them all" '! matched "$c"'
done
for c in "deno eval x" "php -r x" "lua -e x" "python3.12 -c x" "/usr/bin/perl -e x"; do
  it "$c matches no rule, because only the usual spelling of each listed interpreter is denied and the sandbox confines the rest" '! matched "$c"'
done

group "主な決めのルール"
for cmd in sudo eval "sh -c" "bash -c" "chmod 777" "npm publish" nc; do
  it "$cmd is denied" 'in_layer deny "Bash($cmd *)"'
done
for cmd in rm "git reset" "git rebase" "git merge" "git clean" ssh bunx "npm install"; do
  it "$cmd asks" 'in_layer ask "Bash($cmd *)"'
done
for cmd in "git status" "git diff" "git log" "git commit" "git stash" "git clone" "npm test"; do
  it "$cmd is allowed" 'in_layer allow "Bash($cmd *)"'
done

group "sandbox"
sb() { jq -c ".sandbox$1" "$tpl"; }
excluded() { jq -e --arg c "$1" ".sandbox.excludedCommands | index([\$c]) != null" "$tpl" >/dev/null 2>&1; }
it "the sandbox is enabled, so every Bash command and its child processes write only inside the repository and the temp directory" \
  '[ "$(sb .enabled)" = true ]'
it "commands cannot retry outside the sandbox, because that retry would only ask a human and the point is not to depend on one" \
  '[ "$(sb .allowUnsandboxedCommands)" = false ]'
it "sandboxed commands are not auto-allowed, so the ask and deny rules above keep deciding" \
  '[ "$(sb .autoAllowBashIfSandboxed)" = null ]'
it "it does not fail when the sandbox is unavailable, so setup does not lock out native Windows, where commands then run unsandboxed" \
  '[ "$(sb .failIfUnavailable)" = null ]'
it "it allows only GitHub and the main package registries, so curl, git, and npm reach them without a prompt and any other host is asked in the default mode and refused in auto mode" \
  '[ "$(sb .network.allowedDomains)" = "[\"github.com\",\"api.github.com\",\"registry.npmjs.org\",\"pypi.org\",\"files.pythonhosted.org\"]" ]'
it "it sets no other network key, so an unlisted host still reaches a human instead of being refused outright" \
  '[ "$(jq -c "[.sandbox.network|keys[]]" "$tpl")" = "[\"allowedDomains\"]" ]'
it "it denies reading .env and every .env.* file in the sandbox, including names no rule lists" \
  '[ "$(sb .filesystem.denyRead)" = "[\"**/.env\",\"**/.env.*\"]" ]'
it "it leaves .envrc readable, because direnv config is meant to be read and secrets belong in .env" \
  '[ "$(jq "[.sandbox.filesystem.denyRead[]|select(test(\"\\\\.env\\\\*\"))]|length" "$tpl")" = 0 ]'
it "it lets the sandbox read .env.example again, because it holds names, not values, and the code needs it" \
  '[ "$(sb .filesystem.allowRead)" = "[\"**/.env.example\"]" ]'
it "it adds no write paths, because the repository, the temp directory, and the .claude settings are covered by the defaults" \
  '[ "$(jq -c "[.sandbox.filesystem|keys[]]" "$tpl")" = "[\"allowRead\",\"denyRead\"]" ]'
for form in "git switch *" "git checkout *" "git pull *" "git fetch *" "git push *" "git stash *" "git merge *" "git rebase *" "git reset *"; do
  it "$form runs outside the sandbox when run alone, because inside it git cannot rewrite protected files and a switch half-succeeds with exit 0" \
    'excluded "$form"'
done
it "gh runs outside the sandbox, because it fails TLS verification under the macOS sandbox" 'excluded "gh *"'
for cmd in ssh scp rsync sftp; do
  it "$cmd runs outside the sandbox, where it works at all, and still asks a human every time" 'excluded "$cmd *" && in_layer ask "Bash($cmd *)"'
done
it "no excluded command is an interpreter, shell, or file writer, which would carry any write out of the sandbox" \
  '[ "$(jq "[.sandbox.excludedCommands[] | select(test(\"^(git|gh|ssh|scp|rsync|sftp) \") | not)] | length" "$tpl")" = 0 ]'
it "git commands that only read or commit stay inside the sandbox" '! excluded "git commit *" && ! excluded "git add *" && ! excluded "git status *"'

finish
