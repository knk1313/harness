#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
script="$root/scripts/review/coverage.sh"

folder() {
  local d
  d=$(tmpdir)
  printf '%s\n' a.txt "sub/メモ 1.md" key.pem > "$d/files.txt"
  echo key.pem > "$d/omitted.txt"
  echo "$d"
}
run() { out=$(bash "$script" "$@" 2>/dev/null); code=$?; }

d=$(folder)
printf '%s\n' "sub/メモ 1.md" a.txt > "$d/reviewed.txt"
run "$d"
it "exits 0 and prints nothing when every changed file was read, in any order" '[ "$code" = 0 ] && [ -z "$out" ]'
echo a.txt > "$d/reviewed.txt"
run "$d"
it "exits 4 and prints each changed file that was not read" '[ "$code" = 4 ] && [ "$out" = "sub/メモ 1.md" ]'
it "leaves out omitted files, because the report already names them as not opened" '! grep -q key.pem <<<"$out"'
printf '%s\n' a.txt "sub/メモ 1.md" not-in-the-diff.txt > "$d/reviewed.txt"
run "$d"
it "ignores a name that is not in the diff" '[ "$code" = 0 ] && [ -z "$out" ]'
printf '%s\n' "a.txt.bak" "sub/メモ" > "$d/reviewed.txt"
run "$d"
it "matches whole names only" '[ "$code" = 4 ] && [ "$(wc -l <<<"$out" | tr -d " ")" = 2 ]'
rm "$d/reviewed.txt"
run "$d"
it "counts every file as not read when the list is missing, so a stage that stopped early does not look complete" \
  '[ "$code" = 4 ] && [ "$(wc -l <<<"$out" | tr -d " ")" = 2 ]'
: > "$d/omitted.txt"
run "$d"
it "still counts every file as not read when nothing was omitted either" '[ "$code" = 4 ] && [ "$(wc -l <<<"$out" | tr -d " ")" = 3 ]'
: > "$d/reviewed.txt"
run "$d"
it "treats an empty list like a missing one" '[ "$code" = 4 ] && [ "$(wc -l <<<"$out" | tr -d " ")" = 3 ]'
rm "$d/reviewed.txt"
echo key.pem > "$d/omitted.txt"
echo key.pem > "$d/files.txt"
run "$d"
it "exits 0 when every changed file was omitted" '[ "$code" = 0 ] && [ -z "$out" ]'
run "$(tmpdir)"
it "exits 2 for a folder that diff.sh did not make" '[ "$code" = 2 ]'
run
it "exits 2 without a folder" '[ "$code" = 2 ]'
it "changes nothing in the folder" '[ "$(ls "$d" | tr "\n" " ")" = "files.txt omitted.txt " ]'

finish
