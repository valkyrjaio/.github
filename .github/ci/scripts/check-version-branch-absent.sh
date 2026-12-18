#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Version branch gate.
#
# Fails the run when the major version branch is already there, so that a run
# cannot cut a branch over one that holds work.
#
# Reads REPOSITORY, BRANCH and GH_TOKEN from the environment. REPOSITORY names
# the repository the branch belongs to, in `owner/name` form.
#
# Usage:
#
#     .github/ci/scripts/check-version-branch-absent.sh
# ---------------------------------------------------------------------------

# The `run-script` action invokes this script, so it sets `set -euo pipefail`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -euo pipefail

if gh api "repos/${REPOSITORY}/branches/${BRANCH}" --silent 2>/dev/null; then
  echo "Major version branch '$BRANCH' already exists! Aborting."
  exit 1
fi
echo "Branch '$BRANCH' does not exist. Proceeding."
