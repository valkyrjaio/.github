#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Build timestamp.
#
# A release records the moment it was built. This script writes that moment in
# Mountain Standard Time, which is the zone the project reports releases in.
#
# The value carries the time of day, which the release date does not. A release
# note shows the date alone, and a build records the full moment.
#
# Writes the timestamp to the step output `date`.
#
# Usage:
#
#     dot-github/.github/ci/scripts/get-build-timestamp.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

FORMATED_DATE=$(TZ='America/Phoenix' date '+%B %-d %Y %T MST')

echo "date=$FORMATED_DATE" >> "$GITHUB_OUTPUT";
