#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Release notes cleanup.
#
# Keeps the list of changes and drops the rest of the generated notes, so the
# changelog entry holds the changes alone. The generator writes three sections,
# and the script drops "Full Changelog", then "New Contributors", then the
# "What's Changed" heading above the list.
#
# The line numbers come from the notes as the generator wrote them. The drop of
# one line runs last, because it moves every line below it. A drop that ran
# after it would begin one line too late and leave a line behind. The two drops
# that run to the end are safe in either order, because the earlier one removes
# everything the later one removes.
#
# Reads RELEASE_NOTES from the environment, and writes `notes` to
# $GITHUB_OUTPUT.
#
# Usage:
#
#     dot-github/.github/ci/scripts/clean-release-notes.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

START_FROM=$(echo -n "$RELEASE_NOTES" | awk "/What's Changed/{ print NR; exit }" -)
DROP_FROM_CONTRIBUTORS=$(echo -n "$RELEASE_NOTES" | awk "/New Contributors/{ print NR; exit }" -)
DROP_FROM_FULL_CHANGELOG=$(echo -n "$RELEASE_NOTES" | awk "/Full Changelog/{ print NR; exit }" -)

if [[ ! -z "$DROP_FROM_FULL_CHANGELOG" ]]; then
    RELEASE_NOTES=$(echo -n "$RELEASE_NOTES" | sed "${DROP_FROM_FULL_CHANGELOG},$ d")
fi

if [[ ! -z "$DROP_FROM_CONTRIBUTORS" ]]; then
    RELEASE_NOTES=$(echo -n "$RELEASE_NOTES" | sed "${DROP_FROM_CONTRIBUTORS},$ d")
fi

if [[ ! -z "$START_FROM" ]]; then
    RELEASE_NOTES=$(echo -n "$RELEASE_NOTES" | sed "${START_FROM}d")
fi

{
  echo 'notes<<EOF'
  echo "$RELEASE_NOTES"
  echo EOF
} >> "$GITHUB_OUTPUT";
