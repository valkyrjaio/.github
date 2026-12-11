#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Go CI tool run.
#
# Runs the Make targets of one Go CI tool, in the order the resolve step wrote
# them. `set -e` ends the script on the first target that fails, and the step's
# own status is what the job reports.
#
# Reads TARGETS, the space-separated Make targets.
#
# The list goes into an array before the loop reads it. An unquoted string in a
# `for` list is split on spaces and then matched as a glob, so a name holding a
# glob character would be replaced by whatever it matched in the working
# directory. `read -r -a` splits on spaces and matches nothing.
#
# Usage:
#
#     TARGETS='fmt-check lint' .github/ci/scripts/run-go-ci-tool-targets.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e` alone.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

: "${TARGETS:?TARGETS must name at least one Make target}"

read -r -a targets <<< "$TARGETS"

for target in "${targets[@]}"; do
  make "$target"
done
