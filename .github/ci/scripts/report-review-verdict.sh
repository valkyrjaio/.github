#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Review verdict report.
#
# Reports what the review concluded, and fails the job on a verdict that must
# block the merge. No verdict is not an approval: a contract the reviewer did
# not meet is a red check, so a silent failure of the structured output cannot
# read as a clean review.
#
# Reads VERDICT, BLOCKING and FAIL_ON_BLOCKING from the environment.
#
# Usage:
#
#     VERDICT=approved BLOCKING=0 FAIL_ON_BLOCKING=true \\
#       dot-github/.github/ci/scripts/report-review-verdict.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

case "$VERDICT" in
  approved)
    echo 'The reviewer found nothing that must change.'
    ;;
  commented)
    echo 'The reviewer raised observations only. Read them on the pull request.'
    ;;
  changes_requested)
    printf 'The reviewer reports %s finding(s) to fix before merge.\n' "${BLOCKING:-one or more}"
    echo 'Read them on the pull request.'

    if [[ "$FAIL_ON_BLOCKING" == 'true' ]]; then
      exit 1
    fi
    ;;
  errored)
    echo 'The review did not complete, so nothing was concluded about this change.'
    exit 1
    ;;
  *)
    printf 'The review reported no verdict this job understands: %s\n' "${VERDICT:-none}"
    exit 1
    ;;
esac
