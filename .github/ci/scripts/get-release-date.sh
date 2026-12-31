#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Release date.
#
# Reports the date that the changelog entry carries. The zone is fixed, so a
# release names the same date wherever the runner sits.
#
# Writes `date` to $GITHUB_OUTPUT. It reads no variable of its own.
#
# Usage:
#
#     dot-github/.github/ci/scripts/get-release-date.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

FORMATED_DATE=$(TZ='America/Phoenix' date +%Y-%m-%d)

echo "date=$FORMATED_DATE" >> "$GITHUB_OUTPUT";
