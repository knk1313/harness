#!/usr/bin/env bash
set -u
repo=${1:-.}
mode=${2:-}
tpl="$(cd "$(dirname "$0")/../.." && pwd)/templates/setup/settings.json"
[ -d "$repo" ] || { echo "ディレクトリがない: $repo" >&2; exit 2; }
target="$repo/.claude/settings.json"
if [ -f "$target" ]; then
  jq empty "$target" 2>/dev/null || { echo "JSONではない: $target" >&2; exit 2; }
  existing=$(cat "$target")
else
  existing='{}'
fi

merged=$(jq -n --argjson e "$existing" --slurpfile t "$tpl" '
  def uniq: reduce .[] as $x ([]; if index([$x]) then . else . + [$x] end);
  reduce ("allow", "ask", "deny") as $k ($e;
    .permissions[$k] = ((.permissions[$k] // []) + $t[0].permissions[$k] | uniq))')

if [ "$mode" = "--write" ]; then
  mkdir -p "$repo/.claude"
  printf '%s\n' "$merged" > "$target"
else
  jq -rn --argjson e "$existing" --argjson m "$merged" '
    ("allow", "ask", "deny") as $k
    | ($m.permissions[$k] - ($e.permissions[$k] // []))[] | "+ \($k) \(.)"'
fi
