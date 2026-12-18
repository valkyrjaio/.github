#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Dependency update change detection.
#
# Reports whether the update left an unstaged change to a tracked file. The
# steps that commit the update and open its pull request read the report, so
# they run only when the update moved something.
#
# The script is language agnostic. Every language's dependency update reads the
# working tree the same way, so each one calls this rather than carrying a copy.
#
# Reads GITHUB_OUTPUT from the environment, and writes `has-changes` to it.
#
# Usage:
#
#     .github/ci/scripts/check-dependency-changes.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

if git diff --quiet; then
  echo "No dependency updates found."
  echo "has-changes=false" >> "$GITHUB_OUTPUT"
else
  echo "Dependency updates found."
  echo "has-changes=true" >> "$GITHUB_OUTPUT"
fi
