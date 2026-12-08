#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"

group "テストの一時ディレクトリ"
base=$(cd "${TMPDIR:-/tmp}" && pwd -P)
made=$(tmpdir)
it "tmpdir creates a directory under TMPDIR, because the sandbox lets tests write only there, and macOS mktemp -d without a template ignores TMPDIR" \
  '[ -d "$made" ] && case "$(cd "$made" && pwd -P)" in "$base"/*) true ;; *) false ;; esac'
it "the directory still exists after tmpdir returns through \$(...), so a test does not have to recreate it" '[ -d "$made" ]'
it "two calls give two different directories" '[ "$(tmpdir)" != "$made" ]'
probe="$made/probe.sh"
printf '. "%s/tests/lib.sh"\ntmpdir\n' "$root" > "$probe"
left=$(bash "$probe")
it "the directories are removed when the test file exits" '[ -n "$left" ] && [ ! -e "$left" ]'

finish
