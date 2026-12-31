#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Release type detection.
#
# Reports whether the version names a release candidate, so a later step marks
# the release a prerelease.
#
# Reads VERSION from the environment, and writes `is-rc` to $GITHUB_OUTPUT.
#
# Usage:
#
#     dot-github/.github/ci/scripts/detect-release-type.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

if [[ "$VERSION" =~ -RC[0-9]+$ ]]; then
  echo "is-rc=true" >> "$GITHUB_OUTPUT"
else
  echo "is-rc=false" >> "$GITHUB_OUTPUT"
fi
