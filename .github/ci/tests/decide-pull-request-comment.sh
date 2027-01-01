#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Tests of decide-pull-request-comment.sh.
#
# Usage:
#
#     .github/ci/tests/decide-pull-request-comment.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$SCRIPT_DIR/../scripts/decide-pull-request-comment.sh"
REPO='valkyrjaio/.github'
FORK='contributor/.github'
REPORT=$'Coverage is 99%s of 100%:\n\n```\na\\nb.md\n```'

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
failures=0

# check <name> <has key> <event> <head repo> <body> <exit status> <output> <summary>
check() {
  local name="$1"
  local expected_status="$6"
  local expected_output="$7"
  local expected_summary="$8"
  local status=0
  local output
  local summary

  : > "$work/output"
  : > "$work/summary"

  HAS_APP_KEY="$2" EVENT_NAME="$3" HEAD_REPO="$4" BODY="$5" GH_REPO="$REPO" MARKER='test-check' \
    GITHUB_OUTPUT="$work/output" GITHUB_STEP_SUMMARY="$work/summary" \
    "$SCRIPT" > "$work/log" 2>&1 || status=$?

  output="$(<"$work/output")"
  summary="$(<"$work/summary")"

  # The substitution strips newlines, so a summary of blank lines would read as an empty one.
  [[ -z "$summary" && -s "$work/summary" ]] && summary='(blank lines)'

  if [[ "$status" == "$expected_status" && "$output" == "$expected_output" && "$summary" == "$expected_summary" ]]; then
    echo "ok: $name"
    return
  fi

  echo "FAILED: $name"
  printf '  status  %q, expected %q\n' "$status" "$expected_status"
  printf '  output  %q, expected %q\n' "$output" "$expected_output"
  printf '  summary %q, expected %q\n' "$summary" "$expected_summary"
  cat "$work/log"
  failures=$((failures + 1))
}

check 'fork without a key, failed check' false pull_request "$FORK" "$REPORT" 0 'can-comment=false' "$REPORT"
check 'fork without a key, passed check' false pull_request "$FORK" '' 0 'can-comment=false' ''
check 'deleted fork without a key' false pull_request '' "$REPORT" 0 'can-comment=false' "$REPORT"
check 'fork with a key' true pull_request "$FORK" "$REPORT" 0 'can-comment=true' ''
check 'own pull request without a key' false pull_request "$REPO" "$REPORT" 1 '' ''
check 'own pull request with a key' true pull_request "$REPO" "$REPORT" 0 'can-comment=true' ''
check 'fork without a key, pull_request_target' false pull_request_target "$FORK" "$REPORT" 1 '' ''
check 'event with no pull request, without a key' false workflow_dispatch '' "$REPORT" 1 '' ''

if [[ "$failures" -gt 0 ]]; then
  echo "$failures cases failed."
  exit 1
fi
