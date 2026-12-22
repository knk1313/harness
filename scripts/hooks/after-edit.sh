#!/usr/bin/env bash
set -u

command -v jq >/dev/null 2>&1 || exit 0
file=$(jq -j '.tool_input.file_path | strings' 2>/dev/null && printf x) || exit 0
file=${file%x}
[ -n "$file" ] || exit 0
case "$file" in /*) ;; *) file=./$file ;; esac
[ -f "$file" ] && [ -r "$file" ] || exit 0
size=$(wc -c <"$file") || exit 0
[ $((size + 0)) -le 1048576 ] || exit 0

report() {
  local shown=${file//$'\n'/?}
  shown=${shown//$'\r'/?}
  shown=${shown//$'\033'/?}
  printf 'after-edit: %s\n%s\n' "$shown" "$1" >&2
  exit 2
}

brief() { awk 'NR <= 5 { print substr($0, 1, 200) }'; }

check_shell() {
  local first="" interp="" out
  IFS= read -r first <"$file"
  first=${first%$'\r'}
  case "$first" in
    '#!'*)
      set -f
      set -- ${first#??}
      set +f
      interp=${1:-}
      interp=${interp##*/}
      if [ "$interp" = env ]; then
        shift
        while [ $# -gt 0 ]; do
          case "$1" in -* | *=*) shift ;; *) break ;; esac
        done
        interp=${1:-}
        interp=${interp##*/}
      fi
      case "$interp" in bash | sh) ;; *) return 0 ;; esac
      ;;
  esac
  out=$(bash -n <"$file" 2>&1) || report "$(printf '%s\n' "$out" | brief)"
}

check_json() {
  local out
  case "/$file" in
    */tsconfig*.json | */jsconfig*.json | */.vscode/* | */devcontainer.json | */.devcontainer.json | */.devcontainer/* | */.eslintrc.json) return 0 ;;
  esac
  out=$(jq empty <"$file" 2>&1) || report "$(printf '%s\n' "$out" | brief)"
}

utf8_locale() {
  local loc n
  for loc in C.UTF-8 C.utf8 en_US.UTF-8 en_US.utf8; do
    n=$({ printf '\343\201\202' | LC_ALL=$loc wc -m; } 2>/dev/null)
    if [ $((n + 0)) -eq 1 ]; then
      printf '%s' "$loc"
      return 0
    fi
  done
  return 1
}

count() { { LC_ALL=$1 wc -m; } 2>/dev/null; }

check_markdown() {
  local dir name root loc now before
  [ ! -L "$file" ] || return 0
  command -v git >/dev/null 2>&1 || return 0
  unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE
  dir=${file%/*}
  dir=${dir:-/}
  name=${file##*/}
  root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || return 0
  [ -f "$root/AGENTS.md" ] && [ -r "$root/AGENTS.md" ] || return 0
  grep -qF '10,000' "$root/AGENTS.md" && grep -qF 'wc -m' "$root/AGENTS.md" || return 0
  loc=$(utf8_locale) || return 0
  now=$(count "$loc" <"$file")
  now=$((now + 0))
  [ "$now" -gt 10000 ] || return 0
  if git -C "$dir" cat-file -e "HEAD:./$name" 2>/dev/null; then
    before=$(git -C "$dir" cat-file blob "HEAD:./$name" 2>/dev/null | count "$loc")
    before=$((before + 0))
    if [ "$before" -gt 10000 ]; then
      [ "$now" -gt "$before" ] || return 0
      report "$now characters: already over the 10,000 limit in HEAD ($before), so it must not grow"
    fi
  fi
  report "$now characters: over the 10,000 limit in AGENTS.md (wc -m); cut it or split the file"
}

case "$file" in
  *.sh) check_shell ;;
  *.json) check_json ;;
  *.md) check_markdown ;;
esac
exit 0
