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

finish
