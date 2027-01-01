#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Psalm type coverage check.
#
# Psalm reports an expression without an inferred type in its statistics only.
# An explicit `@var mixed` silences the matching issue, so the run passes. This
# script reads the output of a run with `--stats`, and it fails when one
# expression has no inferred type.
#
# It reads the count of each file, because a percentage can round to 100. An
# output that it cannot read fails, and so does an output whose counts disagree
# with its summary line.
#
# Reads PSALM_OUTPUT, the path of the file that holds the output.
#
# Usage:
#
#     composer psalm-stats > /tmp/psalm.log 2>&1
#     PSALM_OUTPUT=/tmp/psalm.log .github/ci/scripts/psalm-type-coverage-check.sh
# ---------------------------------------------------------------------------

set -euo pipefail

: "${PSALM_OUTPUT:?PSALM_OUTPUT is required}"

if [[ ! -f "$PSALM_OUTPUT" ]]; then
    printf 'No Psalm output at %s.\n' "$PSALM_OUTPUT" >&2
    exit 1
fi

# One line of the statistics: `99.123% src/Http/Request.php (2 mixed)`.
FILE_LINE='^[0-9.]+% (.+) \(([0-9]+) mixed\)$'
SUMMARY_LINE='^Psalm was able to infer types for ([0-9.,]+)% of the codebase$'

SUMMARY=''
FILES=0
TOTAL=0
GAPS=''

while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ "$line" =~ $SUMMARY_LINE ]]; then
        SUMMARY="${BASH_REMATCH[1]}"
    elif [[ "$line" =~ $FILE_LINE ]]; then
        FILES=$((FILES + 1))

        if [[ "${BASH_REMATCH[2]}" -gt 0 ]]; then
            TOTAL=$((TOTAL + BASH_REMATCH[2]))
            GAPS+="$(printf '%4d  %s' "${BASH_REMATCH[2]}" "${BASH_REMATCH[1]}")"$'\n'
        fi
    fi
done < "$PSALM_OUTPUT"

if [[ -z "$SUMMARY" || "$FILES" -eq 0 ]]; then
    printf 'The Psalm output holds no type statistics. Run Psalm with --stats.\n' >&2
    exit 1
fi

if [[ "$TOTAL" -gt 0 ]]; then
    printf 'FAIL  Psalm infers no type for %d expression(s):\n\n' "$TOTAL"
    printf '%s' "$GAPS" | sort -rn
    printf '\nGive each one its real type. Run "composer psalm-stats" locally to see the count of each file.\n'
    exit 1
fi

# Psalm prints `100` only when no expression lacks a type, and four decimals otherwise.
if [[ "$SUMMARY" != '100' ]]; then
    printf 'Psalm infers %s%% of the types, but no file in its statistics has a gap.\n' "$SUMMARY" >&2
    exit 1
fi

printf 'PASS  Psalm infers a type for every expression in %d file(s).\n' "$FILES"
