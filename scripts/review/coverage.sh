#!/usr/bin/env bash
set -u -o pipefail

[ $# = 1 ] && [ -f "$1/files.txt" ] && [ -f "$1/omitted.txt" ] || {
  echo "使い方: coverage.sh <diff.sh が出したフォルダ>" >&2
  exit 2
}
read_list="$1/reviewed.txt"
[ -f "$read_list" ] || read_list=/dev/null
left=$(cat "$1/omitted.txt" "$read_list" | LC_ALL=C awk '!second { done[$0] = 1; next } !($0 in done)' - second=1 "$1/files.txt")
[ -n "$left" ] || exit 0
printf '%s\n' "$left"
exit 4
