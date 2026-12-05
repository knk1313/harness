#!/usr/bin/env bash
set -u
root=$(cd "$(dirname "$0")/../.." && pwd)
doc="$root/commands/publish.md"
pass=0
fail=0

check() { if eval "$2"; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL: %s\n' "$1"; fi; }
readme_section() { awk '/^## 4\./{f=1;next} /^## /{f=0} f' "$doc"; }

check "the README step says to write the README in Japanese" 'readme_section | grep -q "in Japanese"'
check "the README step says to proofread it with docs-rules" 'readme_section | grep -q "docs-rules"'
check "the README step asks for an English translation only when overseas users are expected" 'readme_section | grep -q "overseas users.*README.en.md"'
check "the README step does not suggest README.ja.md as the translation" '! readme_section | grep -q "README.ja.md"'

printf '%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" = 0 ]
