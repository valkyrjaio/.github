#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Next major version.
#
# Writes the major version that the new version branch carries, which is one
# past the latest. An empty LATEST_MAJOR_VERSION falls back to the last two
# digits of the current year, less one, so that the version this script writes
# is the current year.
#
# Reads LATEST_MAJOR_VERSION from the environment, and writes `version` to
# `$GITHUB_OUTPUT`.
#
# Usage:
#
#     dot-github/.github/ci/scripts/determine-next-major-version.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

if [[ -z "$LATEST_MAJOR_VERSION" ]]; then
  YEAR=$(date +%Y)
  YEAR_SHORT="${YEAR:2}"
  LATEST_MAJOR_VERSION=$((YEAR_SHORT - 1))
  echo "LATEST_MAJOR_VERSION not set, falling back to current year minus one: $LATEST_MAJOR_VERSION"
fi
NEW_VERSION=$((LATEST_MAJOR_VERSION + 1))
echo "version=$NEW_VERSION" >> "$GITHUB_OUTPUT"
