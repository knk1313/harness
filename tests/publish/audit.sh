#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
audit="$root/scripts/publish/audit.sh"
work=$(tmpdir)

audit_with() {
  rm -rf "$work/r"; mkdir -p "$work/r"
  (cd "$work/r" && git init -q && echo x > README.md && for f in "$@"; do echo x > "$f"; done && git add -A)
  bash "$audit" "$work/r" 2>/dev/null
}

group "README の翻訳の判定"
out=$(audit_with)
it "without a translated README, the translation line is not-applicable" 'echo "$out" | grep -q -- "-- README translation"'
out=$(audit_with README.ja.md)
it "README.ja.md counts as a translated README" 'echo "$out" | grep -q "OK README.ja.md"'
out=$(audit_with README.en.md)
it "README.en.md counts as a translated README" 'echo "$out" | grep -q "OK README.en.md"'
out=$(audit_with README.ja.md README.en.md)
it "when both translations exist, both are named" 'echo "$out" | grep -q "OK README.ja.md, README.en.md"'

group "package.json の名前の判定"
named() { rm -rf "$work/r"; mkdir -p "$work/r"; printf '{"name":"%s"}\n' "$1" > "$work/r/package.json"; (cd "$work/r" && git init -q && git add -A); bash "$audit" "$work/r" 2>/dev/null; }
out=$(named r)
it "a name equal to the repository name is OK" 'echo "$out" | grep -q "OK package.json の name"'
out=$(named @owner/r)
it "an npm scope in front of the repository name is OK, because dropping it would rename a published package" 'echo "$out" | grep -q "OK package.json の name"'
out=$(named @owner/other)
it "a scoped name that differs after the scope is NG, and the whole name is shown" 'echo "$out" | grep -qF "NG package.json の name (@owner/other)"'

finish
