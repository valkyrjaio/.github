#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Decide whether a run can comment on its pull request.
#
# GitHub gives no secret to a `pull_request` run from a fork, so that run has no
# app key and cannot comment. The script then writes the report to the job
# summary instead. A missing key in every other run is a fault, and it fails.
#
# Reads HAS_APP_KEY, EVENT_NAME, HEAD_REPO, GH_REPO, MARKER, and BODY from the
# environment. HAS_APP_KEY is `true` or `false`, so the key itself never reaches
# this script.
#
# Writes `can-comment` to GITHUB_OUTPUT.
#
# Usage:
#
#     .github/ci/scripts/decide-pull-request-comment.sh
# ---------------------------------------------------------------------------

# A composite action step invokes this script, so it sets `set -euo pipefail`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -euo pipefail

if [[ "$HAS_APP_KEY" == 'true' ]]; then
  echo 'can-comment=true' >> "$GITHUB_OUTPUT"
  exit 0
fi

# An empty HEAD_REPO is an event with no pull request, so it is not a fork.
if [[ "$EVENT_NAME" != 'pull_request' || -z "$HEAD_REPO" || "$HEAD_REPO" == "$GH_REPO" ]]; then
  echo "The app ID or the private key is missing, so the $MARKER comment cannot be updated." >&2
  echo 'Only a pull request from a fork runs without them. Check the secrets that the caller passes.' >&2
  exit 1
fi

echo 'can-comment=false' >> "$GITHUB_OUTPUT"

if [[ -z "$BODY" ]]; then
  echo "A pull request from a fork gets no comment, and $MARKER has nothing to report."
  exit 0
fi

printf '%s\n\n' "$BODY" >> "$GITHUB_STEP_SUMMARY"
echo "A pull request from a fork gets no comment, so the $MARKER report is in the job summary."
