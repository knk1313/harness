#!/usr/bin/env bash
set -u
root=$(cd "$(dirname "$0")/../.." && pwd)
audit="$root/scripts/publish/audit.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
pass=0
fail=0

check() { if eval "$2"; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL: %s\n' "$1"; fi; }
repo() {
  rm -rf "$work/r"; mkdir -p "$work/r"
  (cd "$work/r" && git init -q && echo x > README.md && for f in "$@"; do echo x > "$f"; done && git add -A)
  bash "$audit" "$work/r" 2>/dev/null
}

out=$(repo)
check "without a translated README, the translation line is not-applicable" 'echo "$out" | grep -q -- "-- README translation"'
check "without a translated README, the translation line is not marked OK" '! echo "$out" | grep -q "OK README\.\(ja\|en\)\.md"'
out=$(repo README.ja.md)
check "README.ja.md counts as a translated README" 'echo "$out" | grep -q "OK README.ja.md"'
out=$(repo README.en.md)
check "README.en.md counts as a translated README" 'echo "$out" | grep -q "OK README.en.md"'
out=$(repo README.ja.md README.en.md)
check "when both translations exist, both are named" 'echo "$out" | grep -q "OK README.ja.md" && echo "$out" | grep -q "README.en.md"'

printf '%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" = 0 ]
