#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Review requester check.
#
# Writes whether the person who asked for the review is the reviewer. The label
# says that a review was asked for, and this says who asked. The review spends
# the reviewer's own Claude subscription, so only that person may start it, on
# any author's pull request.
#
# Takes the most recent actor to apply the label. If somebody else applies it
# again after the reviewer removes it, that later actor is the one who asked.
#
# Reads GH_TOKEN, GH_REPO, PR_NUMBER and REVIEWER from the environment, and
# writes `requested` to `$GITHUB_OUTPUT`.
#
# Usage:
#
#     GH_TOKEN=... GH_REPO=owner/name PR_NUMBER=1 REVIEWER=login \
#       dot-github/.github/ci/scripts/check-review-requester.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

REQUESTER=$(gh api "repos/$GH_REPO/issues/$PR_NUMBER/timeline" --paginate \
  --jq '[.[] | select(.event == "labeled" and .label.name == "claude-review") | .actor.login] | last // ""')

if [[ "$REQUESTER" == "$REVIEWER" ]]; then
  echo "requested=true" >> "$GITHUB_OUTPUT"
  echo "Review requested by $REQUESTER."
else
  echo "requested=false" >> "$GITHUB_OUTPUT"
  echo "Label applied by '${REQUESTER:-unknown}', not '$REVIEWER'. Skipping."
fi
