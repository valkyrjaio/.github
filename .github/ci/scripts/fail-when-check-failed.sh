#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Fail the job when the check step reported a failure.
#
# A check workflow runs its check with continue-on-error, so that the step which
# comments on the pull request still runs. This script then fails the job, which
# the comment step cannot do.
#
# Reads OUTCOME from the environment. It holds the outcome of the check step.
#
# Usage:
#
#     dot-github/.github/ci/scripts/fail-when-check-failed.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

if [[ "$OUTCOME" != 'success' ]]; then
  echo 'The check reported a failure. Its output is above, and on the pull request or in the job summary.'

  exit 1
fi
