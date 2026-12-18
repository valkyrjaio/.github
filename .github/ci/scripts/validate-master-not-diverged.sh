#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Master divergence gate.
#
# Fails the run when master holds a commit that the source branch does not,
# because the force push that follows the rebase rewrites every such commit.
# An open pull request based on master then names a commit that is gone.
#
# A run that sets ALLOW_DIVERGED to `true` rewrites them deliberately.
#
# Reads SOURCE_BRANCH and ALLOW_DIVERGED from the environment. ALLOW_DIVERGED
# is read with a default, so a hand run that sets only SOURCE_BRANCH reads as
# a run that declines the override. SOURCE_BRANCH carries no default.
#
# The working directory is a full clone, because the count reads both remote
# branches.
#
# Usage:
#
#     .github/ci/scripts/validate-master-not-diverged.sh
# ---------------------------------------------------------------------------

# The `run-script` action invokes this script, so it sets `set -euo pipefail`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -euo pipefail

AHEAD=$(git rev-list --count "origin/${SOURCE_BRANCH}..origin/master")

echo "master holds $AHEAD commit(s) that $SOURCE_BRANCH does not."

if [[ "$AHEAD" -ne 0 ]] && [[ "${ALLOW_DIVERGED:-}" != "true" ]]; then
  echo "Refusing to rebase. The force push rewrites those $AHEAD commit(s), which exist only on master."
  echo "Every open pull request based on master then points at commits that no longer exist."
  echo "Run this workflow again with allow_diverged set to rebase them deliberately."

  exit 1
fi

if [[ "$AHEAD" -eq 0 ]]; then
  echo "The rebase replays nothing onto master, so it cannot rewrite history. Proceeding."
else
  echo "allow_diverged is set, so the rebase rewrites those $AHEAD commit(s). Proceeding."
fi
