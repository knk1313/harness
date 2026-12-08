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

merged=$(jq -n --argjson e "$existing" --slurpfile t "$tpl" '
  def uniq: reduce .[] as $x ([]; if index([$x]) then . else . + [$x] end);
  def keep($a; $b):
    if $a == null then $b
    elif ($a | type) == "object" and ($b | type) == "object" then
      reduce ($b | keys_unsorted[]) as $k ($a; .[$k] = keep($a[$k]; $b[$k]))
    elif ($a | type) == "array" and ($b | type) == "array" then $a + $b | uniq
    elif ($a | type) == ($b | type) then $a
    else error("type") end;
  reduce ("allow", "ask", "deny") as $k ($e;
    .permissions[$k] = ((.permissions[$k] // []) + $t[0].permissions[$k] | uniq))
  | .sandbox = keep($e.sandbox; $t[0].sandbox)' 2>/dev/null)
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
    (("allow", "ask", "deny") as $k
      | ($m.permissions[$k] - ($e.permissions[$k] // []))[] | "+ \($k) \(.)"),
    (($e.sandbox // {}) as $es | $m.sandbox | paths as $p | getpath($p) as $v
      | select(($p | map(type) | index("number")) == null)
      | ($p | join(".")) as $name
      | if ($v | type) == "array" then ($v - ($es | getpath($p) // []))[] | "+ sandbox \($name) \(.)"
        elif ($v | type) != "object" and ($es | getpath($p)) == null then "+ sandbox \($name) \($v)"
        else empty end)'
fi
