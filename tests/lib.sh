root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
pass=0
fail=0

group() {
  if [ -n "${VERBOSE:-}" ]; then printf '## %s\n' "$1"; fi
  return 0
}

it() {
  if (eval "$2"); then
    pass=$((pass + 1))
    if [ -n "${VERBOSE:-}" ]; then printf 'ok: %s\n' "$1"; fi
  else
    fail=$((fail + 1)); printf 'FAIL: %s\n' "$1"
  fi
}

finish() {
  printf '%s passed, %s failed\n' "$pass" "$fail"
  [ "$fail" = 0 ]
}

_tmproot=$(mktemp -d "${TMPDIR:-/tmp}/harness-test.XXXXXX")
trap 'rm -rf "$_tmproot"' EXIT

tmpdir() {
  mktemp -d "$_tmproot/t.XXXXXX"
}
