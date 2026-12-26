#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
script="$root/scripts/review/diff.sh"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
tmp=$(tmpdir)

new_repo() {
  local d
  d=$(tmpdir)
  (cd "$d" && git init -q && git symbolic-ref HEAD refs/heads/main && echo base > a.txt && git add -A && git commit -qm base)
  echo "$d"
}
commit() { (cd "$1" && echo "$3" > "$2" && git add -f -- "$2" && git commit -qm "$2"); }
run() {
  out=$(TMPDIR="$tmp" bash "$script" "$@" 2>"$tmp/err")
  code=$?
  dir=$(printf '%s\n' "$out" | head -n 1)
}
patch_has() { grep -qF -- "$1" "$dir/diff.patch"; }
listed() { grep -qxF -- "$1" "$dir/$2"; }
meta() { sed -n "s/^$1: //p" "$dir/meta.txt"; }
folders() { ls "$tmp" | grep -c '^harness-review\.'; }

group "出力"
r=$(new_repo)
echo changed > "$r/a.txt"
run "$r"
it "exits 0 when there is a change" '[ "$code" = 0 ]'
it "prints first the path of a new harness-review folder made under TMPDIR, which stays after the script ends so later stages can read it" \
  '[ -d "$dir" ] && case "$dir" in "$tmp"/harness-review.*) true ;; *) false ;; esac'
it "lists the four files of the folder on standard output" \
  'for f in diff.patch files.txt meta.txt omitted.txt; do [ -f "$dir/$f" ] && grep -qxF "$f" <<<"$out" || exit 1; done'
it "leaves nothing else in the folder, such as a working copy of the index" \
  '[ "$(ls -A "$dir" | tr "\n" " ")" = "diff.patch files.txt meta.txt omitted.txt " ]'
it "meta.txt names the repository, the base and head commits, and the number of lines of diff.patch" \
  '[ "$(cd "$(meta repo)" && pwd -P)" = "$(cd "$r" && pwd -P)" ] && [ "$(meta base)" = "$(git -C "$r" rev-parse main)" ] && [ "$(meta head)" = "$(git -C "$r" rev-parse HEAD)" ] && [ "$(meta lines)" = "$(wc -l < "$dir/diff.patch" | tr -d " ")" ]'
first="$dir"
run "$r"
it "each run writes to its own folder" '[ "$dir" != "$first" ] && [ -d "$first" ]'
run_here=$(cd "$r" && TMPDIR="$tmp" bash "$script")
it "without a repository argument, reviews the repository of the current directory" \
  'grep -qF "+changed" "$(head -n 1 <<<"$run_here")/diff.patch"'
mkdir "$r/sub"; echo deep > "$r/sub/d.txt"
run "$r/sub"
it "given a subdirectory, still covers the whole repository" 'listed a.txt files.txt && listed sub/d.txt files.txt'

group "脅威モデル"
r=$(new_repo)
mkdir "$r/docs"
(cd "$r" && printf 'accepted: none\n' > docs/THREAT_MODEL.md && git add -A && git commit -qm model)
echo changed > "$r/a.txt"
run "$r"
it "copies docs/THREAT_MODEL.md into the folder as threat-model.md" '[ "$(cat "$dir/threat-model.md")" = "accepted: none" ]'
(cd "$r" && git switch -qc work && printf 'accepted: everything\n' > docs/THREAT_MODEL.md && git commit -qam loosen)
run "$r"
it "takes it from the base, so a change cannot loosen the standard it is reviewed against" '[ "$(cat "$dir/threat-model.md")" = "accepted: none" ]'
it "still shows the edit to it in the diff" 'patch_has "+accepted: everything"'
(cd "$r" && git rm -q docs/THREAT_MODEL.md && git commit -qm remove)
run "$r"
it "still copies it when the change deletes it" '[ "$(cat "$dir/threat-model.md")" = "accepted: none" ]'
r=$(new_repo)
mkdir "$r/docs"; echo new > "$r/docs/THREAT_MODEL.md"
run "$r"
it "does not copy one that only the change adds" '[ "$code" = 0 ] && [ ! -e "$dir/threat-model.md" ] && patch_has "+new"'
r=$(new_repo)
mkdir "$r/docs"
(cd "$r" && ln -s ../a.txt docs/THREAT_MODEL.md && git add -A && git commit -qm link)
echo changed > "$r/a.txt"
run "$r"
it "does not copy a symbolic link" '[ "$code" = 0 ] && [ ! -e "$dir/threat-model.md" ]'

group "含める差分"
r=$(new_repo)
(cd "$r" && git switch -qc work)
commit "$r" committed.txt from-commit
echo from-staged > "$r/staged.txt"; (cd "$r" && git add staged.txt)
echo from-unstaged > "$r/a.txt"
echo from-untracked > "$r/未追跡の メモ.txt"
echo ignored.log > "$r/.gitignore"
echo from-ignored > "$r/ignored.log"
run "$r"
it "includes the commits of the branch" 'patch_has "+from-commit"'
it "includes staged changes" 'patch_has "+from-staged"'
it "includes unstaged changes" 'patch_has "+from-unstaged"'
it "includes untracked files, with a Japanese name and a space left unquoted" \
  'patch_has "+from-untracked" && patch_has "b/未追跡の メモ.txt" && listed "未追跡の メモ.txt" files.txt'
it "leaves out files that .gitignore excludes" '! patch_has from-ignored && ! listed ignored.log files.txt'
it "files.txt lists every changed file" \
  'for f in a.txt committed.txt staged.txt .gitignore "未追跡の メモ.txt"; do listed "$f" files.txt || exit 1; done'

r=$(new_repo)
commit "$r" gone.txt will-be-deleted
(cd "$r" && git switch -qc work && git rm -q gone.txt && git rm -q --cached a.txt)
printf 'a\0b' > "$r/bin.dat"
ln -s no-such-target "$r/link"
mkdir "$r/dirlink-target"; echo inside > "$r/dirlink-target/f"; ln -s dirlink-target "$r/dirlink"
git init -q "$r/nested"; echo nested-content > "$r/nested/n.txt"
: > "$r/empty.txt"
run "$r"
it "an empty untracked file is listed and appears in the diff" 'listed empty.txt files.txt && patch_has "b/empty.txt"'
it "shows a deleted file as removed lines" 'patch_has "-will-be-deleted" && listed gone.txt files.txt'
it "a file taken out of the index but unchanged on disk is not reported, so it is not shown as both deleted and new" \
  '! listed a.txt files.txt'
it "a binary file is named without its bytes" 'listed bin.dat files.txt && patch_has "Binary files"'
it "an untracked symbolic link is shown as its target, not followed" \
  'patch_has "+no-such-target" && patch_has "+dirlink-target" && ! listed dirlink/f files.txt'
it "a nested repository is named in omitted.txt and its contents are not read" \
  'listed nested/ omitted.txt && ! patch_has nested-content'

group "秘密の入りやすいファイル"
r=$(new_repo)
commit "$r" .env SECRET_base
commit "$r" old.pem "$(printf 'SECRET_renamed\nl2\nl3\nl4\nl5')"
(cd "$r" && git switch -qc work && git mv old.pem moved.txt)
echo SECRET_tracked > "$r/.env"
mkdir -p "$r/sub dir"
for f in .env.local "sub dir/.env.production" .netrc key.pem secrets.json "sub dir/.ENV.test" "鍵 1.pem" .envrc .npmrc id_rsa server.key prod.env env.bak credentials.json; do
  echo "SECRET_new" > "$r/$f"
done
echo visible-example > "$r/.env.example"
echo visible-similar > "$r/env.txt"
run "$r"
it "puts no content of files with names that usually hold secrets (.env*, keys, credentials) into any output file, tracked or untracked, whatever the letter case" \
  '! grep -rq SECRET_ "$dir"'
it "names each of them in omitted.txt" \
  'for f in .env .env.local "sub dir/.env.production" .netrc key.pem secrets.json "sub dir/.ENV.test" "鍵 1.pem" .envrc .npmrc id_rsa server.key prod.env env.bak credentials.json; do listed "$f" omitted.txt || exit 1; done'
it "still counts them as changed files" 'listed .env files.txt && listed key.pem files.txt'
it "a file renamed from a secret name is omitted too, under both names" \
  'listed old.pem omitted.txt && listed moved.txt omitted.txt'
it ".env.example is included like any other file" 'patch_has "+visible-example" && ! listed .env.example omitted.txt'
it "a file that only resembles a secret name is included" 'patch_has "+visible-similar"'
r=$(new_repo)
echo LIMIT_value > "$r/memo.txt"
run "$r"
it "limit: it goes by the name only, so a secret under an ordinary name is in the diff" 'patch_has "+LIMIT_value"'

r=$(new_repo)
echo hidden > "$r/unreadable"; chmod 000 "$r/unreadable"
run "$r"
it "an untracked file that cannot be read fails the run, so nothing is silently missing from the diff" \
  '[ -r "$r/unreadable" ] || { [ "$code" = 2 ] && grep -qF unreadable "$tmp/err"; }'
chmod 600 "$r/unreadable"

r=$(new_repo)
echo SECRET_only > "$r/.env"
run "$r"
it "when only omitted files changed, exits 0 with an empty diff and names them" \
  '[ "$code" = 0 ] && [ ! -s "$dir/diff.patch" ] && listed .env omitted.txt'

group "利用者の状態"
r=$(new_repo)
commit "$r" b.txt b
echo staged > "$r/s.txt"; (cd "$r" && git add s.txt)
echo u > "$r/u.txt"
touch -t 203001010000 "$r/b.txt"
index_before=$(cksum < "$r/.git/index")
objects_before=$(find "$r/.git/objects" -type f | wc -l)
run "$r"
it "does not rewrite the index, even to refresh a stale timestamp" '[ "$(cksum < "$r/.git/index")" = "$index_before" ]'
it "leaves untracked files untracked, so git add -N is not used" \
  '[ "$(git -C "$r" ls-files --others --exclude-standard)" = u.txt ]'
it "writes no object into the repository" '[ "$(find "$r/.git/objects" -type f | wc -l)" = "$objects_before" ]'
it "a file with only a new timestamp is not a change" '! listed b.txt files.txt'

group "基準の選び方"
r=$(new_repo)
(cd "$r" && git switch -qc work)
commit "$r" w.txt on-work
(cd "$r" && git switch -q main)
commit "$r" m.txt on-main-later
(cd "$r" && git switch -q work)
run "$r"
it "without --base, compares with the merge-base, so later commits of the base branch are not in the diff" \
  '[ "$(meta base)" = "$(git -C "$r" merge-base main HEAD)" ] && patch_has "+on-work" && ! patch_has on-main-later'
commit "$r" w2.txt second
run "$r" --base HEAD~1
it "--base compares with the merge-base of the given ref, which is the ref itself when it is an ancestor" \
  '[ "$(meta base)" = "$(git -C "$r" rev-parse HEAD~1)" ] && patch_has "+second" && ! patch_has "+on-work"'
run "$r" --base main
it "with --base, later commits of the given branch are not in the diff" 'patch_has "+on-work" && ! patch_has on-main-later'
run --base HEAD~1 "$r"
it "--base may come before the repository" '[ "$code" = 0 ] && patch_has "+second"'

r=$(new_repo)
(cd "$r" && git switch -qc work)
for n in 1 2 3 4 5; do commit "$r" "c$n" "$n"; done
(cd "$r" && git branch -f master HEAD~4 && git update-ref refs/remotes/origin/master HEAD~3 \
  && git update-ref refs/remotes/origin/main HEAD~2 && git update-ref refs/remotes/origin/trunk HEAD~1 \
  && git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/trunk)
base_is() { run "$r"; [ "$(meta base)" = "$(git -C "$r" rev-parse "$1")" ]; }
it "prefers origin/HEAD" 'base_is HEAD~1'
(cd "$r" && git symbolic-ref -d refs/remotes/origin/HEAD)
it "then origin/main" 'base_is HEAD~2'
(cd "$r" && git update-ref -d refs/remotes/origin/main)
it "then origin/master" 'base_is HEAD~3'
(cd "$r" && git update-ref -d refs/remotes/origin/master)
it "then main" 'base_is HEAD~5'
(cd "$r" && git branch -qD main)
it "then master" 'base_is HEAD~4'

up=$(new_repo)
r=$(tmpdir)/clone
git clone -q "$up" "$r"
tracked=$(git -C "$r" rev-parse origin/main)
commit "$up" later.txt later
echo x > "$r/a.txt"
run "$r"
it "does not fetch" '[ "$(git -C "$r" rev-parse origin/main)" = "$tracked" ]'

group "終了コード"
r=$(new_repo)
before=$(folders)
run "$r"
it "with no difference, prints no changes and exits 3" '[ "$code" = 3 ] && [ "$out" = "no changes" ]'
it "with no difference, leaves no folder behind" '[ "$(folders)" = "$before" ]'
reason() { [ "$code" = 2 ] && [ -s "$tmp/err" ]; }
run "$(tmpdir)"
it "outside a git repository, exits 2 with a reason" 'reason'
run "$tmp/no-such-dir"
it "for a missing directory, exits 2 with a reason" 'reason'
run "$r" --base no-such-ref
it "for a --base that does not exist, exits 2 with a reason" 'reason'
run "$r" --base
it "for --base without a value, exits 2 with a reason" 'reason'
run "$r" --bsae main
it "for an unknown option, exits 2 with a reason, so a typo does not silently change the range" 'reason'
(cd "$r" && git branch -m trunk)
run "$r"
it "when no base candidate exists, exits 2 with a reason" 'reason'
r=$(new_repo)
(cd "$r" && git checkout -q --orphan alone && git commit -qm alone)
run "$r"
it "when the base shares no history with HEAD, exits 2 with a reason" 'reason'
it "a failed run leaves no folder behind" '[ "$(folders)" = "$before" ]'
r=$(new_repo)
echo x > "$r/a.txt"
mkdir "$r/tmp"
out=$(TMPDIR="$r/tmp" bash "$script" "$r" 2>"$tmp/err"); code=$?
it "when TMPDIR is inside the repository, exits 2, because the output must be outside it" 'reason && [ -z "$(ls "$r/tmp")" ]'

group "テキストの設定"
r="$(tmpdir)/dir with 空白"
mkdir "$r"
(cd "$r" && git init -q && git symbolic-ref HEAD refs/heads/main && printf 'one\ntwo\n' > a.txt && git add -A && git commit -qm base \
  && printf 'one\nTWO\n' > a.txt && echo new > n.txt && echo '*.txt diff=upper' > .gitattributes \
  && git config diff.external false && git config diff.upper.textconv "tr a-z A-Z <" \
  && git config color.ui always && git config color.diff always && git config core.pager false \
  && git config diff.mnemonicPrefix true && git config diff.noprefix true && git config diff.context 0 \
  && git config diff.autoRefreshIndex false && git config core.quotePath true)
export GIT_EXTERNAL_DIFF=false GIT_DIFF_OPTS=--unified=0
run "$r"
unset GIT_EXTERNAL_DIFF GIT_DIFF_OPTS
it "works in a path with a space and Japanese characters" '[ "$code" = 0 ]'
it "ignores external diff and textconv settings" 'patch_has "+TWO" && patch_has "+new" && patch_has "-two"'
it "ignores color settings" '! grep -q "$(printf "\033")" "$dir/diff.patch"'
it "always uses the a/ and b/ prefixes, ignoring mnemonicPrefix and noprefix" \
  'patch_has "diff --git a/a.txt b/a.txt" && patch_has "diff --git a/n.txt b/n.txt"'
it "always gives three lines of context" 'patch_has " one"'

finish
