#!/usr/bin/env bash
set -u
repo=${1:-.}
mode=${2:-}
tpl="$(cd "$(dirname "$0")/../.." && pwd)/templates/setup/settings.json"
[ -d "$repo" ] || { echo "ディレクトリがない: $repo" >&2; exit 2; }
target="$repo/.claude/settings.json"
if [ -f "$target" ]; then
  existing=$(cat "$target")
else
  existing='{}'
fi

retired="$(dirname "$tpl")/retired.json"
merged=$(jq -n --argjson e "$existing" --slurpfile t "$tpl" --slurpfile r "$retired" '
  def uniq: reduce .[] as $x ([]; if index([$x]) then . else . + [$x] end);
  reduce ("allow", "ask", "deny") as $k ($e;
    .permissions[$k] = ((.permissions[$k] // []) + $t[0].permissions[$k] - ($r[0].permissions[$k] // []) | uniq))' 2>/dev/null)
if [ -z "$merged" ]; then
  echo "既存の設定を読めない、または形が違う: $target" >&2
  exit 2
fi

if [ "$mode" = "--write" ]; then
  mkdir -p "$repo/.claude"
  tmp=$(mktemp "$repo/.claude/settings.json.XXXXXX")
  printf '%s\n' "$merged" > "$tmp" && mv "$tmp" "$target"
else
  jq -rn --argjson e "$existing" --argjson m "$merged" '
    ("allow", "ask", "deny") as $k
    | (($m.permissions[$k] - ($e.permissions[$k] // []))[] | "+ \($k) \(.)"),
      ((($e.permissions[$k] // []) - $m.permissions[$k])[] | "- \($k) \(.)")'
fi
