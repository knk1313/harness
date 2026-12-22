#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"

hook="$root/scripts/hooks/after-edit.sh"
config="$root/hooks/hooks.json"
work=$(tmpdir)

feed() {
  printf '%s' "$1" | bash "$hook" >"$work/out" 2>"$work/err"
  code=$?
}
run() {
  feed "$(jq -n --arg p "$1" '{tool_name:"Write",tool_input:{file_path:$p}}')"
}
silent() { [ "$code" = 0 ] && [ ! -s "$work/out" ] && [ ! -s "$work/err" ]; }
reported() { [ "$code" = 2 ] && [ ! -s "$work/out" ] && grep -qF -- "$1" "$work/err"; }
put() {
  mkdir -p "$(dirname -- "$1")"
  printf '%s\n' "$2" >"$1"
}
chars() { awk -v n="$1" 'BEGIN { for (i = 0; i < n; i++) printf "%s", "あ" }' >"$2"; }
rule='Keep each Markdown file within 10,000 characters (count with `wc -m` in a UTF-8 locale)'
newrepo() {
  repo=$(tmpdir)
  git -C "$repo" init -q
  put "$repo/AGENTS.md" "${1-$rule}"
}
commit() {
  git -C "$repo" add -A
  git -C "$repo" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false commit -q -m t
}

group "hooks.json"
entry='.hooks.PostToolUse'
it "hooks.json registers exactly one PostToolUse entry, for Write and Edit only, so files rewritten by the shell are not checked" \
  '[ "$(jq -r "$entry|length" "$config")" = 1 ] && [ "$(jq -r "$entry[0].matcher" "$config")" = "Write|Edit" ]'
it "the hook runs the script through bash with the plugin root quoted, so a plugin path with spaces works" \
  '[ "$(jq -r "$entry[0].hooks[0].command" "$config")" = "bash \"\${CLAUDE_PLUGIN_ROOT}/scripts/hooks/after-edit.sh\"" ]'
it "the hook is a command hook that gives up after 10 seconds" \
  '[ "$(jq -r "$entry[0].hooks[0]|.type+\" \"+(.timeout|tostring)" "$config")" = "command 10" ]'
it "the script that hooks.json points at exists" '[ -f "$hook" ]'
it "the repository JSON check in AGENTS.md covers hooks.json" 'grep "^| JSON validity" "$root/AGENTS.md" | grep -qF "hooks/*.json"'

group "shell scripts"
put "$work/ok.sh" 'echo ok'
run "$work/ok.sh"
it "says nothing and exits 0 for a valid script" silent
put "$work/bad.sh" 'if true; then'
run "$work/bad.sh"
it "exits 2 and names the file and the reason on stderr for a syntax error" 'reported "$work/bad.sh" && grep -qi "syntax" "$work/err"'
for bang in '#!/bin/sh' '#!/bin/bash -e' '#! /usr/bin/env bash' '#!/usr/bin/env -S bash -eu'; do
  put "$work/bang.sh" "$bang
if true; then"
  run "$work/bang.sh"
  it "checks a script whose shebang is $bang" 'reported bang.sh'
done
for bang in '#!/bin/zsh' '#!/usr/bin/env zsh' '#!/usr/bin/env python3' '#!/usr/bin/fish'; do
  put "$work/other.sh" "$bang
if true; then"
  run "$work/other.sh"
  it "skips a script whose shebang is $bang, because bash cannot judge its syntax" silent
done
put "$work/run.sh" "touch '$work/executed'"
run "$work/run.sh"
it "never executes the script it checks" 'silent && [ ! -e "$work/executed" ]'
awk 'BEGIN { print "x=("; for (i = 0; i < 50; i++) printf ")"; for (i = 0; i < 2000; i++) printf "a"; print "" }' >"$work/long.sh"
run "$work/long.sh"
it "cuts a long reason, so one broken file does not flood the context" 'reported long.sh && [ "$(wc -c <"$work/err")" -lt 2000 ]'

group "JSON"
put "$work/ok.json" '{"a":1}'
run "$work/ok.json"
it "says nothing for valid JSON" silent
put "$work/bad.json" '{"a":1,}'
run "$work/bad.json"
it "exits 2 and names the file and the reason for broken JSON" 'reported "$work/bad.json" && grep -qi "parse" "$work/err"'
: >"$work/empty.json"
run "$work/empty.json"
it "accepts an empty JSON file, as jq does, because an empty placeholder is not a syntax slip" silent
for name in tsconfig.json tsconfig.build.json jsconfig.json jsconfig.app.json .vscode/settings.json \
  devcontainer.json .devcontainer.json .devcontainer/a/b.json .eslintrc.json; do
  put "$work/jsonc/$name" '{ // comment
}'
  run "$work/jsonc/$name"
  it "skips $name, where comments are customary" silent
done

group "Markdown"
newrepo
chars 10000 "$repo/a.md"
LC_ALL=C LANG=C run "$repo/a.md"
it "accepts exactly 10,000 characters even when the caller's locale is C, so multibyte text is not counted as bytes" silent
chars 10001 "$repo/a.md"
LC_ALL=C LANG=C run "$repo/a.md"
it "reports a new file over 10,000 characters with its count" 'reported a.md && grep -q "10001" "$work/err"'
mkdir -p "$repo/docs/deep"
chars 10001 "$repo/docs/deep/b.md"
run "$repo/docs/deep/b.md"
it "takes the rule from the AGENTS.md at the root of the repository that holds the file" 'reported b.md'
newrepo
chars 9000 "$repo/a.md"
commit
chars 10001 "$repo/a.md"
run "$repo/a.md"
it "reports a file that grows from within the limit to over it" 'reported a.md'
newrepo
chars 12000 "$repo/a.md"
commit
run "$repo/a.md"
it "says nothing for a file already over the limit in HEAD that has not grown" silent
chars 11000 "$repo/a.md"
run "$repo/a.md"
it "says nothing for a file already over the limit in HEAD that got shorter but is still over" silent
chars 12001 "$repo/a.md"
run "$repo/a.md"
it "reports a file already over the limit in HEAD that grew" 'reported a.md && grep -q "12000" "$work/err"'
newrepo "no limit here"
chars 10001 "$repo/a.md"
run "$repo/a.md"
it "does not check Markdown when AGENTS.md has no limit rule" silent
newrepo 'at most 10,000 characters'
chars 10001 "$repo/a.md"
run "$repo/a.md"
it "needs both 10,000 and wc -m in AGENTS.md before it checks" silent
newrepo
rm "$repo/AGENTS.md"
chars 10001 "$repo/a.md"
run "$repo/a.md"
it "does not check Markdown when the repository has no AGENTS.md" silent
plain=$(tmpdir)
put "$plain/AGENTS.md" "$rule"
chars 10001 "$plain/a.md"
GIT_CEILING_DIRECTORIES=$(dirname "$plain") run "$plain/a.md"
it "does not check Markdown outside a git repository, where there is no HEAD to compare with" silent
newrepo
chars 12000 "$repo/long.md"
ln -s long.md "$repo/link.md"
commit
run "$repo/link.md"
it "skips a symbolic link to Markdown, because HEAD holds the link and not the text to compare with" silent

group "file names"
for name in 'a b.sh' '日本語.sh' $'new\nline.sh' $'dir\nx/y z.sh' 'q"$(touch pwned).sh'; do
  put "$work/names/$name" 'if true; then'
  run "$work/names/$name"
  it "checks a file whose name is $(printf '%q' "$name")" '[ "$code" = 2 ] && [ -s "$work/err" ]'
done
it "does not expand anything written in a file name" '[ ! -e "$work/names/pwned" ] && [ ! -e pwned ]'
put "$work/names/-n.sh" 'if true; then'
cd "$work/names" || exit 1
run "-n.sh"
it "does not take a relative file name that starts with a dash as an option" 'reported "-n.sh"'
cd "$root" || exit 1
newrepo
chars 10001 "$repo/-日本 語.md"
run "$repo/-日本 語.md"
it "compares Markdown with HEAD for a name with a dash, spaces and Japanese" 'reported "-日本 語.md"'

group "the hook's own trouble never stops the work"
feed 'not json {'
it "says nothing for broken input" silent
feed ''
it "says nothing for empty input" silent
feed '{"tool_input":{}}'
it "says nothing when file_path is missing" silent
feed '{"tool_input":{"file_path":3}}'
it "says nothing when file_path is not a string" silent
run "$work/none.sh"
it "says nothing when the file does not exist" silent
mkdir "$work/folder.sh"
run "$work/folder.sh"
it "says nothing when the path is not a regular file" silent
put "$work/locked.json" '{'
chmod 000 "$work/locked.json"
run "$work/locked.json"
it "says nothing when the file cannot be read (not observable as root)" '[ -r "$work/locked.json" ] || silent'
awk 'BEGIN { print "{"; for (i = 0; i < 20000; i++) printf "%060d\n", i }' >"$work/huge.json"
run "$work/huge.json"
it "skips a file over 1 MiB, so the check stays well inside the timeout" silent
put "$work/a.txt" 'if true; then {'
run "$work/a.txt"
it "leaves other kinds of files alone" silent
nojq=$(tmpdir)
for c in bash cat; do ln -s "$(command -v $c)" "$nojq/$c"; done
printf '{"tool_input":{"file_path":"%s"}}' "$work/bad.sh" | PATH="$nojq" bash "$hook" >"$work/out" 2>"$work/err"
code=$?
it "says nothing when jq is not installed" silent

group "README"
for readme in README.md README.en.md; do
  it "$readme tells how to stop the hook and lists the hooks folder" \
    'grep -q "disableAllHooks" "$root/$readme" && grep -q "^| \`hooks/\`" "$root/$readme"'
done

finish
