#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Review completion guard.
#
# Fails the job when the review step did not complete. The verdict steps run
# under `!cancelled()`, so they report what they can before this guard ends the
# job on the failure itself.
#
# `fail-when-check-failed.sh` guards a check rather than a review, and it names
# the check in its message, so the two stay apart.
#
# Reads REVIEW_OUTCOME from the environment.
#
# Usage:
#
#     REVIEW_OUTCOME=success \\
#       dot-github/.github/ci/scripts/fail-when-review-incomplete.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

if [[ "$REVIEW_OUTCOME" != 'success' ]]; then
  echo 'The review did not complete. Its output is above.'

  exit 1
fi
