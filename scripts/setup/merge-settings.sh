#!/usr/bin/env bash
set -u
repo=${1:-.}
mode=${2:-}
tpldir="$(cd "$(dirname "$0")/../.." && pwd)/templates/setup"
tpl="$tpldir/settings.json"
hookfile=".claude/hooks/no-shell-write.sh"
[ -d "$repo" ] || { echo "ディレクトリがない: $repo" >&2; exit 2; }
target="$repo/.claude/settings.json"
if [ -f "$target" ]; then
  existing=$(cat "$target")
else
  existing='{}'
fi

merged=$(jq -n --argjson e "$existing" --slurpfile t "$tpl" '
  def uniq: reduce .[] as $x ([]; if index([$x]) then . else . + [$x] end);
  reduce ("allow", "ask", "deny") as $k ($e;
    .permissions[$k] = ((.permissions[$k] // []) + $t[0].permissions[$k] | uniq))
  | reduce ($t[0].hooks | to_entries[] | .key as $ev | .value[] | {ev: $ev, g: .}) as $x (.;
      ([.hooks[$x.ev] // [] | .[].hooks[].command]) as $have
      | if any($x.g.hooks[].command; . as $c | $have | index([$c]))
        then . else .hooks[$x.ev] = ((.hooks[$x.ev] // []) + [$x.g]) end)' 2>/dev/null)
if [ -z "$merged" ]; then
  echo "既存の設定を読めない、または形が違う: $target" >&2
  exit 2
fi

if [ "$mode" = "--write" ]; then
  mkdir -p "$repo/.claude"
  tmp=$(mktemp "$repo/.claude/settings.json.XXXXXX")
  printf '%s\n' "$merged" > "$tmp" && mv "$tmp" "$target"
  if [ ! -e "$repo/$hookfile" ]; then
    mkdir -p "$repo/$(dirname "$hookfile")"
    cp "$tpldir/hooks/$(basename "$hookfile")" "$repo/$hookfile"
  fi
else
  jq -rn --argjson e "$existing" --argjson m "$merged" '
    ("allow", "ask", "deny") as $k
    | ($m.permissions[$k] - ($e.permissions[$k] // []))[] | "+ \($k) \(.)"'
  jq -rn --argjson e "$existing" --argjson m "$merged" '
    $m.hooks // {} | to_entries[] | .key as $ev
    | (.value - ($e.hooks[$ev] // []))[] | .matcher as $mt | .hooks[]
    | "+ hook \($ev) \($mt // "*") \(.command)"'
  [ -e "$repo/$hookfile" ] || echo "+ file $hookfile"
fi
