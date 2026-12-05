#!/usr/bin/env bash
set -u
root=$(cd "$(dirname "$0")/../.." && pwd)
tpl="$root/templates/setup/settings.json"
merge="$root/scripts/setup/merge-settings.sh"
agents="$root/templates/setup/AGENTS.md"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
pass=0
fail=0

ok() { pass=$((pass + 1)); }
ng() { fail=$((fail + 1)); printf 'FAIL: %s\n' "$1"; }
check() { if eval "$2"; then ok; else ng "$1"; fi; }
has() { jq -e --arg r "$2" ".permissions.$1 | index(\$r) != null" "$tpl" >/dev/null 2>&1; }
lacks() { ! has "$1" "$2"; }
newrepo() { rm -rf "$work/r"; mkdir -p "$work/r"; echo "$work/r"; }

check "the template parses as JSON" 'jq empty "$tpl" 2>/dev/null'
check "the template has only the three arrays allow, ask, and deny" \
  '[ "$(jq -c "[.permissions|keys[]]|sort" "$tpl" 2>/dev/null)" = "[\"allow\",\"ask\",\"deny\"]" ]'
check "every rule is a tool name, optionally followed by a parenthesized pattern" \
  '[ "$(jq "[.permissions[][]|select(test(\"^[A-Za-z]+(\\\\(.+\\\\))?\$\")|not)]|length" "$tpl" 2>/dev/null)" = 0 ]'
check "no rule appears in more than one layer" \
  '[ "$(jq "[.permissions[][]]|length-(unique|length)" "$tpl" 2>/dev/null)" = 0 ]'
check "no rule is duplicated within a layer" \
  '[ "$(jq "[.permissions[]|length-(unique|length)]|add" "$tpl" 2>/dev/null)" = 0 ]'

while IFS='|' read -r layer rule; do
  [ -n "$layer" ] || continue
  check "${layer} contains ${rule}" 'has "$layer" "$rule"'
done <<'T'
allow|Bash(git status *)
allow|Bash(git diff *)
allow|Bash(git log *)
allow|Bash(git branch *)
allow|Bash(git add *)
allow|Bash(git commit *)
allow|Bash(git checkout *)
allow|Bash(git switch *)
allow|Bash(git clone *)
allow|Bash(git fetch *)
allow|Bash(git pull *)
allow|Bash(git stash *)
allow|Bash(rg *)
allow|Bash(find *)
allow|Bash(ls *)
allow|Bash(cat *)
allow|Bash(ping *)
allow|Bash(npm run *)
allow|Bash(npm test *)
allow|Bash(npx tsc *)
ask|Bash(rm *)
ask|Bash(mv *)
ask|Bash(git push *)
ask|Bash(git reset *)
ask|Bash(git rebase *)
ask|Bash(git merge *)
ask|Bash(git clean *)
ask|Bash(git branch -D *)
ask|Bash(git stash drop *)
ask|Bash(git stash clear *)
ask|Bash(git submodule *)
ask|Bash(export *)
ask|Bash(kill *)
ask|Bash(killall *)
ask|Bash(pkill *)
ask|Bash(docker *)
ask|Bash(gh *)
ask|Bash(aws *)
ask|Bash(gcloud *)
ask|Bash(curl *)
ask|Bash(wget *)
ask|Bash(ssh *)
ask|Bash(scp *)
ask|Bash(rsync *)
ask|Bash(sftp *)
ask|Bash(bunx *)
ask|Bash(npm install *)
ask|Bash(npm ci *)
ask|Bash(bun install *)
ask|Bash(yarn *)
ask|Bash(pnpm *)
ask|Bash(pip install *)
ask|Bash(uv add *)
ask|Bash(brew *)
ask|Bash(open *)
deny|Bash(sudo *)
deny|Bash(su *)
deny|Bash(doas *)
deny|Bash(chown *)
deny|Bash(chmod 777 *)
deny|Bash(dd *)
deny|Bash(mkfs *)
deny|Bash(diskutil *)
deny|Bash(shutdown *)
deny|Bash(reboot *)
deny|Bash(launchctl *)
deny|Bash(crontab *)
deny|Bash(osascript *)
deny|Bash(eval *)
deny|Bash(sh -c *)
deny|Bash(bash -c *)
deny|Bash(python -c *)
deny|Bash(node -e *)
deny|Bash(rmdir *)
deny|Bash(unlink *)
deny|Bash(shred *)
deny|Bash(nc *)
deny|Bash(telnet *)
deny|Bash(ftp *)
deny|Bash(npm publish *)
deny|Bash(env *)
deny|Bash(printenv *)
deny|Bash(git checkout -- *)
deny|Bash(git checkout .)
deny|Bash(find * -delete*)
deny|Bash(find * -exec rm*)
deny|Bash(find * -execdir*)
deny|Bash(find * -ok*)
deny|Bash(find * -okdir*)
deny|Bash(find * -fprint*)
deny|Bash(find * -fls*)
deny|Bash(find * -fprintf*)
deny|Bash(git push --force*)
deny|Bash(git push * --force*)
deny|Bash(git push -f*)
deny|Bash(git push * -f*)
deny|Bash(git push --delete*)
deny|Bash(git push * --delete*)
deny|Bash(git push * +*)
deny|Bash(git push * :*)
deny|Bash(git push * main)
deny|Bash(git push * master)
deny|Bash(git push *:main)
deny|Bash(git push *:master)
deny|Read(**/.env)
deny|Read(~/.ssh/**)
deny|Read(~/.aws/**)
deny|Read(**/.netrc)
T

check "no bare npx ask rule exists, because ask would override the npx tsc allow" \
  'lacks ask "Bash(npx *)" && lacks ask "Bash(npx)"'
check "no rule makes .env.example unreadable" \
  '[ "$(jq "[.permissions.deny[]|select(test(\"\\\\.env\\\\.\\\\*|\\\\.env\\\\*|example\"))]|length" "$tpl" 2>/dev/null)" = 0 ]'
check "dangerous git push forms are in deny, not in ask" \
  'has deny "Bash(git push * main)" && lacks ask "Bash(git push * main)"'
check "the template does not enable bypassPermissions" \
  '! jq -e ".permissions.defaultMode == \"bypassPermissions\"" "$tpl" >/dev/null 2>&1'

repo=$(newrepo)
out=$(bash "$merge" "$repo" 2>&1); code=$?
check "without --write, no settings file is created in a repository that has none" '[ ! -e "$repo/.claude/settings.json" ]'
check "without --write, the rules to add are listed" 'echo "$out" | grep -q "^+ deny Bash(sudo \*)"'
check "running without --write exits successfully" '[ "$code" = 0 ]'

bash "$merge" "$repo" --write >/dev/null 2>&1
check "--write creates .claude/settings.json" 'jq empty "$repo/.claude/settings.json" 2>/dev/null'
check "the created settings hold the same permissions as the template" \
  '[ "$(jq -S .permissions "$repo/.claude/settings.json" 2>/dev/null)" = "$(jq -S .permissions "$tpl")" ]'
before=$(cat "$repo/.claude/settings.json")
out=$(bash "$merge" "$repo" --write 2>&1)
check "running --write twice leaves the file unchanged" '[ "$(cat "$repo/.claude/settings.json")" = "$before" ]'
check "the list is empty when there is nothing to add" '[ -z "$(bash "$merge" "$repo")" ]'

repo=$(newrepo)
mkdir -p "$repo/.claude"
cat > "$repo/.claude/settings.json" <<'J'
{"model":"opus","permissions":{"allow":["Bash(make *)"],"deny":["Bash(sudo *)","Bash(custom *)"],"defaultMode":"acceptEdits"},"env":{"A":"1"}}
J
bash "$merge" "$repo" --write >/dev/null 2>&1
s="$repo/.claude/settings.json"
check "existing rules are kept" 'jq -e ".permissions.allow|index(\"Bash(make *)\") != null" "$s" >/dev/null && jq -e ".permissions.deny|index(\"Bash(custom *)\") != null" "$s" >/dev/null'
check "settings outside permissions are kept as they are" '[ "$(jq -c "[.model,.env.A,.permissions.defaultMode]" "$s")" = "[\"opus\",\"1\",\"acceptEdits\"]" ]'
check "a rule that already exists is not added twice" '[ "$(jq "[.permissions.deny[]|select(.==\"Bash(sudo *)\")]|length" "$s")" = 1 ]'
check "rules from the template are added" 'jq -e ".permissions.ask|index(\"Bash(rm *)\") != null" "$s" >/dev/null'
check "existing rules come first" '[ "$(jq -r ".permissions.deny[0]" "$s")" = "Bash(sudo *)" ]'

repo=$(newrepo)
mkdir -p "$repo/.claude"
echo '{ broken' > "$repo/.claude/settings.json"
bash "$merge" "$repo" --write >/dev/null 2>&1; code=$?
check "it fails when the existing settings are not JSON" '[ "$code" != 0 ]'
check "it does not rewrite the file when the existing settings are not JSON" '[ "$(cat "$repo/.claude/settings.json")" = "{ broken" ]'

for shape in '{"permissions":{"allow":"x"}}' '[]' '' '{"permissions":[]}'; do
  repo=$(newrepo)
  mkdir -p "$repo/.claude"
  printf '%s' "$shape" > "$repo/.claude/settings.json"
  bash "$merge" "$repo" --write >/dev/null 2>&1; code=$?
  check "it fails on a wrongly shaped existing file: [$shape]" '[ "$code" != 0 ]'
  check "it leaves a wrongly shaped existing file untouched: [$shape]" '[ "$(cat "$repo/.claude/settings.json")" = "$shape" ]'
done

while IFS='|' read -r layer rule; do
  check "${layer} contains ${rule}" 'has "$layer" "$rule"'
done <<'T'
deny|Bash(cat *.env)
deny|Bash(cat */.ssh/*)
deny|Bash(cat */.aws/*)
deny|Bash(cat *.netrc)
deny|Bash(rg *.env)
deny|Bash(rg */.ssh/*)
deny|Bash(rg */.aws/*)
deny|Bash(rg *.netrc)
ask|Bash(git branch -d *)
ask|Bash(git branch --delete *)
ask|Bash(git branch -f *)
ask|Bash(git branch --force *)
ask|Bash(git branch -m *)
ask|Bash(git branch -M *)
T

check "the AGENTS.md template says other readers are not covered by the Read denies" 'grep -q "head" "$agents"'

bash "$merge" "$work/missing" >/dev/null 2>&1; code=$?
check "it fails when the repository path does not exist" '[ "$code" != 0 ]'

setupmd="$root/commands/setup.md"
check "the AGENTS.md template has a Permissions section" 'grep -q "^## Permissions" "$agents"'
check "the AGENTS.md template says ask is skipped under bypassPermissions" 'grep -q "bypassPermissions" "$agents"'
check "the AGENTS.md template says other spellings such as git -C fall back to the prompt" 'grep -q "git -C" "$agents"'
check "the AGENTS.md template says allow is ignored in an untrusted workspace" 'grep -qi "untrusted" "$agents"'
check "the AGENTS.md template stays within 10,000 characters" '[ "$(wc -m < "$agents")" -le 10000 ]'
gitsec() { awk '/^## Git/{f=1;next} /^## /{f=0} f' "$1"; }
check "the AGENTS.md template no longer says never to operate git" '! grep -q "Do not operate git" "$agents"'
check "the Git section of the AGENTS.md template says the settings win over the text" 'gitsec "$agents" | grep -q "settings win"'
for sub in $(jq -r '.permissions.allow[]|select(startswith("Bash(git "))|sub("^Bash\\(git ";"")|split(" ")[0]' "$tpl" | sort -u); do
  check "the Git section of the AGENTS.md template lists the allowed git $sub" 'gitsec "$agents" | grep -q "\`$sub\`"'
done
for sub in $(jq -r '.permissions.ask[]|select(startswith("Bash(git "))|sub("^Bash\\(git ";"")|split(" ")[0]' "$tpl" | sort -u); do
  check "the Git section of the AGENTS.md template lists the asked git $sub" 'gitsec "$agents" | grep -q "\`$sub\`"'
done
check "the Git section of the AGENTS.md template mentions deny for force push" 'gitsec "$agents" | grep -qi "force"'
check "the Git section of the AGENTS.md template says to commit only in separate kinds" 'gitsec "$agents" | grep -qi "kind"'
check "the AGENTS.md template has an English Conventions section and no Japanese one" 'grep -q "^## Conventions" "$agents" && ! grep -q "^## 規約" "$agents"'
check "the Conventions section still requires Japanese commit messages" 'sed -n "/^## Conventions/,\$p" "$agents" | grep -q "Japanese"'
check "the repository AGENTS.md carries the same Conventions section as the template" '[ "$(sed -n "/^## Conventions/,\$p" "$agents")" = "$(sed -n "/^## Conventions/,\$p" "$root/AGENTS.md")" ]'
check "every section heading of the AGENTS.md template is ASCII" '! LC_ALL=C grep -q "^## .*[^ -~]" "$agents"'
check "the repository AGENTS.md carries the same Git section as the template" '[ "$(gitsec "$agents")" = "$(gitsec "$root/AGENTS.md")" ]'
check "the README is Japanese and README.en.md is the English version" 'grep -q "コマンドとスキルの集まり" "$root/README.md" && grep -q "^A set of commands" "$root/README.en.md" && [ ! -e "$root/README.ja.md" ]'
check "each README links to the other" 'grep -q "README.en.md" "$root/README.md" && grep -q "(README.md)" "$root/README.en.md"'

check "the setup procedure tells the user to open the repository once and trust it" 'grep -qi "trust it" "$setupmd"'

printf '%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" = 0 ]
