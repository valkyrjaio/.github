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
# Reads TARGETS, the whitespace-separated Make targets.
#
# TARGETS carries a `:?` guard, which names it when it is unset or empty. The
# check under the split tests the list instead, because a value of whitespace
# alone passes the guard and splits into nothing. A gate that runs nothing
# and succeeds is the failure this pair of checks exists to prevent.
#
# The list goes into an array before the loop reads it. An unquoted string in a
# `for` list is split on `IFS` and then matched as a glob, so a name holding a
# glob character would be replaced by whatever it matched in the working
# directory. `read -r -a` splits on `IFS` and matches nothing, and it reads one
# line, so the expansion turns each newline into a space before the split, and
# the whole value splits the way the `for` list split it.
#
# Usage:
#
#     TARGETS='fmt-check lint' .github/ci/scripts/run-go-ci-tool-targets.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e` alone.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

: "${TARGETS:?TARGETS must name at least one Make target}"

# `read` reads one line, so a newline in the value would end the list early.
# The expansion turns each newline into a space, which is the split that the
# unquoted `for` list got from IFS.
read -r -a targets <<< "${TARGETS//$'\n'/ }"

if [[ "${#targets[@]}" -eq 0 ]]; then
  echo 'TARGETS must name at least one Make target.' >&2
  exit 1
fi

for target in "${targets[@]}"; do
  make "$target"
done
