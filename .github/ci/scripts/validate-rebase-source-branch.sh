#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Rebase source branch gate.
#
# Fails the run unless the source branch is the latest major version branch.
# A later step pushes master with `--force-with-lease`, so the gate keeps the
# run to the one source branch the workflow is written for.
#
# Reads SOURCE_BRANCH and LATEST_MAJOR_VERSION from the environment. An empty
# LATEST_MAJOR_VERSION falls back to the last two digits of the current year,
# which is how a repository names its version branch. The test reads the
# variable with a default, so the fallback runs under `set -u` as well.
#
# Usage:
#
#     .github/ci/scripts/validate-rebase-source-branch.sh
# ---------------------------------------------------------------------------

# The `run-script` action invokes this script, so it sets `set -euo pipefail`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -euo pipefail

SOURCE_MAJOR="${SOURCE_BRANCH%%.*}"

if [[ -z "${LATEST_MAJOR_VERSION:-}" ]]; then
  YEAR=$(date +%Y)
  LATEST_MAJOR_VERSION="${YEAR:2}"
  echo "LATEST_MAJOR_VERSION not set, falling back to current year: $LATEST_MAJOR_VERSION"
fi

echo "Source branch major version: $SOURCE_MAJOR"
echo "Latest major version: $LATEST_MAJOR_VERSION"

if [[ "$SOURCE_MAJOR" != "$LATEST_MAJOR_VERSION" ]]; then
  echo "Only the latest major version branch (${LATEST_MAJOR_VERSION}.x) may be rebased into master."
  echo "To pick a commit onto another version branch use the cherry-pick-commits.yml workflow."

  exit 1
fi

echo "Source branch is the latest major version branch. Proceeding."
