#!/usr/bin/env bash
set -u -o pipefail
shopt -s nocasematch

die() { echo "$1" >&2; exit 2; }
g() { git -c core.quotePath=false -c core.splitIndex=false -c diff.suppressBlankEmpty=false "$@"; }
opts=(--no-color --no-ext-diff --no-textconv --src-prefix=a/ --dst-prefix=b/ --unified=3 --inter-hunk-context=0
  --diff-algorithm=myers --indent-heuristic --submodule=short --ignore-submodules=none -O/dev/null)
secret() {
  case "${1##*/}" in
    .env.example) return 1 ;;
    .env|.env.*|*.env|env.bak|.envrc|.netrc|.npmrc|.pypirc|*.pem|*.key|*.p12|*.pfx|id_rsa|id_dsa|id_ecdsa|id_ed25519|secrets.json|credentials.json) return 0 ;;
  esac
  return 1
}

repo=.
base_ref=""
while [ $# -gt 0 ]; do
  case "$1" in
    --base) [ $# -ge 2 ] && [ -n "$2" ] || die "--base に ref がない"; base_ref="$2"; shift 2 ;;
    -*) die "知らないオプション: $1（使い方: diff.sh [<repo>] [--base <ref>]）" ;;
    *) repo="$1"; shift ;;
  esac
done

cd "$repo" 2>/dev/null || die "ディレクトリがない: $repo"
top=$(git rev-parse --show-toplevel 2>/dev/null) && [ -n "$top" ] || die "git リポジトリではない: $repo"
cd "$top" || die "ディレクトリに入れない: $top"
unset GIT_DIFF_OPTS GIT_EXTERNAL_DIFF
unset GIT_LITERAL_PATHSPECS

if [ -n "$base_ref" ]; then
  git rev-parse -q --verify --end-of-options "$base_ref^{commit}" >/dev/null || die "基準が見つからない: $base_ref"
else
  for ref in refs/remotes/origin/HEAD refs/remotes/origin/main refs/remotes/origin/master refs/heads/main refs/heads/master; do
    git rev-parse -q --verify "$ref^{commit}" >/dev/null && { base_ref="$ref"; break; }
  done
  [ -n "$base_ref" ] || die "基準が見つからない（origin/HEAD、origin/main、origin/master、main、master がない）。--base で指定する"
fi
base=$(git merge-base "$base_ref^{commit}" HEAD 2>/dev/null) || die "基準が見つからない（$base_ref と HEAD に共通の祖先がない）。--base で指定する"
head=$(git rev-parse -q --verify HEAD || echo none)

out=$(mktemp -d "${TMPDIR:-/tmp}/harness-review.XXXXXX") || die "一時フォルダを作れない"
keep=""
trap '[ -n "$keep" ] || rm -rf "$out"' EXIT
case "$(cd "$out" && pwd -P)/" in
  "$(pwd -P)"/*) die "一時フォルダがリポジトリの中になる。TMPDIR をリポジトリの外にする: $out" ;;
esac
work="$out/work"
mkdir "$work" || die "一時フォルダを作れない"

index=$(git rev-parse --git-path index)
if [ -f "$index" ]; then cp -p "$index" "$work/index" || die "index を写せない"; fi
export GIT_INDEX_FILE="$work/index"

g ls-files -z --others --exclude-standard > "$work/untracked" || die "未追跡のファイルを調べられない"
while IFS= read -r -d '' f; do
  read -r mode type sha _ <<<"$(g --literal-pathspecs ls-tree "$base" -- "$f")"
  [ "${type:-}" = blob ] || continue
  g update-index --add --cacheinfo "$mode" "$sha" "$f" || die "index を作れない: $f"
done < "$work/untracked"
g update-index -q --refresh >/dev/null 2>&1
g ls-files -z --others --exclude-standard > "$work/untracked" || die "未追跡のファイルを調べられない"
g diff "${opts[@]}" --no-renames --name-only -z "$base" -- > "$work/tracked" || die "差分を取れない"
g diff "${opts[@]}" -M -l0 --name-status -z "$base" -- > "$work/status" || die "差分を取れない"

: > "$work/files"
: > "$out/omitted.txt"
exclude=(.)
omit() {
  printf '%s\n' "$1" >> "$out/omitted.txt"
  exclude[${#exclude[@]}]=":(top,exclude,literal)$1"
}

while IFS= read -r -d '' status; do
  IFS= read -r -d '' old || break
  case "$status" in
    R*)
      IFS= read -r -d '' new || break
      if secret "$old" || secret "$new"; then omit "$old"; omit "$new"; fi ;;
    *) if secret "$old"; then omit "$old"; fi ;;
  esac
done < "$work/status"

while IFS= read -r -d '' f; do
  printf '%s\n' "$f" >> "$work/files"
done < "$work/tracked"

g diff "${opts[@]}" -M -l0 "$base" -- "${exclude[@]}" > "$out/diff.patch" || die "差分を取れない"

while IFS= read -r -d '' f; do
  printf '%s\n' "$f" >> "$work/files"
  case "$f" in
    */) printf '%s\n' "$f" >> "$out/omitted.txt"; continue ;;
    -) f=./- ;;
  esac
  if secret "$f"; then printf '%s\n' "$f" >> "$out/omitted.txt"; continue; fi
  if [ -L "$f" ]; then
    printf 'diff --git a/%s b/%s\nnew file mode 120000\n--- /dev/null\n+++ b/%s\n@@ -0,0 +1 @@\n+%s\n\\ No newline at end of file\n' \
      "$f" "$f" "$f" "$(readlink "$f")" >> "$out/diff.patch"
    continue
  fi
  g diff "${opts[@]}" --no-index -- /dev/null "$f" > "$work/one"
  [ $? -le 1 ] && [ -s "$work/one" ] || die "差分を取れない: $f"
  cat "$work/one" >> "$out/diff.patch"
done < "$work/untracked"

LC_ALL=C sort -u "$work/files" > "$out/files.txt"
LC_ALL=C sort -u "$out/omitted.txt" > "$work/omitted"
cp "$work/omitted" "$out/omitted.txt"
rm -rf "$work"

read -r mode type sha _ <<<"$(g --literal-pathspecs ls-tree "$base" -- docs/THREAT_MODEL.md)"
case "${mode:-}" in
  100*) g cat-file blob "$sha" > "$out/threat-model.md" || die "脅威モデルを読めない" ;;
esac

if [ ! -s "$out/files.txt" ]; then echo "no changes"; exit 3; fi

{
  echo "repo: $top"
  echo "base: $base"
  echo "base-ref: $base_ref"
  echo "head: $head"
  echo "lines: $(wc -l < "$out/diff.patch" | tr -d ' ')"
} > "$out/meta.txt"

keep=1
echo "$out"
ls "$out"
