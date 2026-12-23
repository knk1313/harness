#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
script="$root/scripts/evals/review.sh"
cases="$root/evals/diff-review"
work=$(tmpdir)

group "ケース"
for name in $(bash "$script" list); do
  it "$name says what is planted and where, inside the changed files" '
    jq -e "(.why | length) > 0 and (.bugs | type) == \"array\"" "$cases/$name/expect.json" >/dev/null &&
    jq -r ".bugs[] | [.file, .from, .to] | @tsv" "$cases/$name/expect.json" | while IFS="	" read -r f a b; do
      [ "$a" -le "$b" ] && [ "$b" -le "$(wc -l < "$cases/$name/after/$f")" ] || exit 1
    done'
done
it "some cases have nothing to find, so that reporting everything does not win" \
  '[ "$(jq -s "[.[] | select(.bugs == [])] | length" "$cases"/*/expect.json)" -ge 3 ]'
bash "$script" prepare pagination "$work/repo"
it "prepares a repository whose change is not committed, on a branch from main" \
  '(cd "$work/repo" && [ "$(git branch --show-current)" = change ] && [ -n "$(git status --porcelain)" ] && [ "$(git rev-parse main)" = "$(git rev-parse HEAD)" ])'
it "leaves the answer out of the prepared repository" '[ -z "$(find "$work/repo" -name "expect.json")" ]'
bash "$script" prepare pagination "$work/repo" 2>/dev/null; code=$?
it "exits 2 instead of writing into a folder that is not empty" '[ "$code" = 2 ]'

group "採点"
res="$work/res"; mkdir "$res"
finding() { jq -cn --arg f "$1" --argjson l "$2" --argjson m "$3" '{file:$f,line:$l,must_fix:$m,what:"x"}'; }
answer() { local n=$1; shift; printf '%s\n' "$@" | jq -s '{findings:., cost:0.5}' > "$res/$n.json"; }
answer skill.pagination.1 "$(finding ./src/list.ts 5 true)" "$(finding src/list.ts 20 true)" "$(finding src/list.ts 9 false)"
answer plain.pagination.1 "$(finding src/list.ts 4 false)"
answer plain.clean-refactor.1 "$(finding src/price.ts 3 true)"
echo '{"oops":1}' > "$res/plain.cache-key.1.json"
out=$(bash "$script" grade "$res"); code=$?
it "counts a bug as found when a must-fix finding is within two lines of it, and a must-fix finding elsewhere as extra" \
  '[ "$code" = 0 ] && grep -qx "| skill | 1 | 1 / 1 | 1 | 0.50 | 0 |" <<<"$out"'
it "does not count a bug that was only mentioned as optional, and counts a missing answer as nothing found" \
  'grep -qx "| plain | 3 | 0 / 2 | 1 | 1.00 | 1 |" <<<"$out"'
answer other.pagination.1 "$(finding src/list.ts 13 true)"
it "accepts the other places listed for a bug that can be fixed in either" \
  'bash "$script" grade "$res" | grep -qx "| other | 1 | 1 / 1 | 0 | 0.50 | 0 |"'
rm "$res/other.pagination.1.json"
it "shows each case per method" 'grep -qx "| pagination | 0 / 1、余計 0 | 1 / 1、余計 1 |" <<<"$out"'
bash "$script" grade "$(tmpdir)" 2>/dev/null; code=$?
it "exits 2 when there is nothing to grade" '[ "$code" = 2 ]'

group "実行"
bin="$work/bin"; mkdir "$bin"
cat > "$bin/claude" <<'F'
#!/usr/bin/env bash
printf '%s|%s\n' "$PWD" "$*" | tr '\n' ' ' >> "$CALLS"; echo >> "$CALLS"
[ -z "${BROKEN:-}" ] || { echo '{"subtype":"error"}'; exit 1; }
echo '{"total_cost_usd":0.25,"structured_output":{"findings":[{"file":"src/list.ts","line":4,"must_fix":true,"what":"x"}]}}'
F
chmod +x "$bin/claude"
export CALLS="$work/calls"
: > "$CALLS"
out=$(PATH="$bin:$PATH" bash "$script" run --runs 2 --case pagination "$work/o" 2>/dev/null)
it "runs both methods the given number of times and grades them" \
  '[ "$(wc -l < "$CALLS" | tr -d " ")" = 4 ] && grep -qx "| skill | 2 | 2 / 2 | 0 | 0.50 | 0 |" <<<"$out" && grep -qx "| plain | 2 | 2 / 2 | 0 | 0.50 | 0 |" <<<"$out"'
it "loads the plugin only for the skill, and keeps the plugins of the user out of both" \
  '[ "$(grep -c -- "--plugin-dir" "$CALLS")" = 2 ] && [ "$(grep -c -- "--setting-sources project" "$CALLS")" = 4 ]'
it "does not hint at the case or the method in the folder name" '! cut -d "|" -f 1 "$CALLS" | grep -qE "pagination|plain|skill"'
it "caps the cost of every call" '[ "$(grep -c -- "--max-budget-usd 2" "$CALLS")" = 4 ]'
it "works only in temporary copies, and removes them" '! grep -q "^$root|" "$CALLS" && [ ! -e "$(head -n 1 "$CALLS" | cut -d "|" -f 1)" ]'
: > "$CALLS"
PATH="$bin:$PATH" bash "$script" run --runs 2 --case pagination "$work/o" >/dev/null 2>&1
it "does not pay again for a result it already has" '[ ! -s "$CALLS" ]'
BROKEN=1 PATH="$bin:$PATH" bash "$script" run --runs 5 --case pagination "$work/b" >/dev/null 2>&1; code=$?
it "stops after three calls in a row without a result, instead of paying for the rest" '[ "$code" = 2 ] && [ "$(wc -l < "$CALLS" | tr -d " ")" = 3 ]'
PATH="$bin:$PATH" bash "$script" run --runs 0 "$work/z" 2>/dev/null; code=$?
it "exits 2 when --runs is not a positive integer" '[ "$code" = 2 ]'

finish
