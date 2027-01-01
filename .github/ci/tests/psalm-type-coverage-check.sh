#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Tests of psalm-type-coverage-check.sh.
#
# Usage:
#
#     .github/ci/tests/psalm-type-coverage-check.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$SCRIPT_DIR/../scripts/psalm-type-coverage-check.sh"
FULL='Psalm was able to infer types for 100% of the codebase'
PARTIAL='Psalm was able to infer types for 99.9531% of the codebase'
TYPED='100.000% ../../../src/Http/Request.php (0 mixed)'
ONE_GAP='99.123% ../../../src/Http/Response.php (1 mixed)'
# A percentage that rounds to 100 beside a count that is not zero.
ROUNDED_GAP='100.000% ../../../src/Queue/Job.php (12 mixed)'

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
failures=0

# check <name> <exit status> <expected text> <line of the Psalm output>...
check() {
  local name="$1"
  local expected_status="$2"
  local expected_text="$3"
  local status=0
  local output

  shift 3
  printf '%s\n' "$@" > "$work/psalm.log"
  output="$(PSALM_OUTPUT="$work/psalm.log" "$SCRIPT" 2>&1)" || status=$?

  if [[ "$status" == "$expected_status" && "$output" == *"$expected_text"* ]]; then
    echo "ok: $name"
    return
  fi

  echo "FAILED: $name"
  printf '  status %q, expected %q\n' "$status" "$expected_status"
  printf '  output %q, expected it to hold %q\n' "$output" "$expected_text"
  failures=$((failures + 1))
}

check 'every expression has a type' 0 'every expression in 1 file(s)' "$FULL" '-----------------' "$TYPED"
check 'one expression has no type' 1 '   1  ../../../src/Http/Response.php' "$PARTIAL" "$TYPED" "$ONE_GAP"
check 'the largest count is first' 1 $'13 expression(s):\n\n  12  ../../../src/Queue/Job.php\n   1  ../../../src/Http/Response.php' \
  "$PARTIAL" "$ONE_GAP" "$ROUNDED_GAP"
check 'the percentage rounds to 100' 1 '  12  ../../../src/Queue/Job.php' "$PARTIAL" "$TYPED" "$ROUNDED_GAP"
check 'the counts disagree with the summary' 1 'no file in its statistics has a gap' "$PARTIAL" "$TYPED"
check 'a run without the statistics of each file' 1 'holds no type statistics' "$FULL"
check 'the statistics without a summary' 1 'holds no type statistics' "$TYPED"
check 'an unknown output' 1 'holds no type statistics' 'Psalm changed its output'
check 'an empty output' 1 'holds no type statistics' ''

if PSALM_OUTPUT="$work/missing.log" "$SCRIPT" > "$work/log" 2>&1 || ! grep -q 'No Psalm output at' "$work/log"; then
  echo 'FAILED: no output file'
  failures=$((failures + 1))
else
  echo 'ok: no output file'
fi

if [[ "$failures" -gt 0 ]]; then
  echo "$failures cases failed."
  exit 1
fi
