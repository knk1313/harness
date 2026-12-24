#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"

group "it の数え方"
probe="$(tmpdir)/probe.sh"
printf '. "%s/tests/lib.sh"\n%s\n' "$root" '
it "leaves early" "for i in 1 2; do exit 1; done"
it "comes after" "true"
finish' > "$probe"
out=$(bash "$probe"); code=$?
it "a condition that calls exit counts as one failure with its name, instead of ending the file without a word" \
  '[ "$code" = 1 ] && grep -qx "FAIL: leaves early" <<<"$out" && grep -qx "1 passed, 1 failed" <<<"$out"'
printf '. "%s/tests/lib.sh"\nx=1\nit "changes a variable" "x=2"\necho "x=$x"\n' "$root" > "$probe"
it "a condition cannot change the variables of the file, so the order of the tests does not matter" 'bash "$probe" | grep -qx "x=1"'

finish
