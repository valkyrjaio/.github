#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Number the branches of an LCOV report.
#
# An LCOV branch line is `BRDA:<line>,<block>,<branch>,<hits>`. coverage.py
# writes text in the branch field, such as `jump to line 57`. The Coveralls
# reporter reads digits there, and it skips every other line without an error,
# so a missed branch shows as full coverage.
#
# This script replaces the text with the position of the branch in its line and
# block, from 0. The line, the block, and the hits stay the same.
#
# Reads LCOV_PATH from the environment. An argument overrides it.
#
# Usage:
#
#     .github/ci/scripts/number-lcov-branches.sh [PATH]
#
# Default: coverage.lcov.
# ---------------------------------------------------------------------------

set -euo pipefail

LCOV_PATH="${1:-${LCOV_PATH:-coverage.lcov}}"

if [[ ! -f "$LCOV_PATH" ]]; then
    printf 'There is no LCOV report at %s.\n' "$LCOV_PATH" >&2
    exit 1
fi

numbered="$(mktemp)"
trap 'rm -f "$numbered"' EXIT

# The branch text can hold a comma, so the hits are the last field and not the fourth.
awk '
    /^SF:/ { split("", next_branch) }
    /^BRDA:/ {
        count = split(substr($0, 6), field, ",")
        key = field[1] "," field[2]
        printf "BRDA:%s,%d,%s\n", key, next_branch[key]++, field[count]
        next
    }
    { print }
' "$LCOV_PATH" > "$numbered"

cat "$numbered" > "$LCOV_PATH"
