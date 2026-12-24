#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
workflow="$root/.github/workflows/check.yml"
has() { grep -qF -- "$1" "$workflow"; }

group "CI"
it "runs on every pull request and on main" 'has "pull_request:" && has "branches: [main]"'
it "runs the checks through scripts/check/run.sh, so AGENTS.md stays the only list of checks" \
  'has "scripts/check/run.sh ." && ! has "tests/"'
it "fails when a check was skipped, because a missing tool would otherwise pass unnoticed" 'has "0 skipped"'
it "keeps the exit code of the checks when the output goes through tee" 'has "set -o pipefail"'
it "runs on macOS too, where bash is 3.2 and the commands are BSD, because the owner works there" 'has "ubuntu-latest, macos-latest"'
it "lets the other system finish when one fails, so both results are visible" 'has "fail-fast: false"'
it "can only read the repository, and leaves no credential for later steps" 'has "contents: read" && has "persist-credentials: false" && ! has "secrets."'
it "does not use pull_request_target, which would run code of a fork with write access" '! has "pull_request_target"'

finish
