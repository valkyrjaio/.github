#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Python CI tool run.
#
# Runs the poe tasks of one Python CI tool, in the order the resolve step wrote
# them. `set -e` ends the script on the first task that fails, and the step's
# own status is what the job reports.
#
# Reads TASKS, the space-separated poe tasks.
#
# TASKS carries a `:?` guard, which names it when it is unset or empty. The
# check under the split tests the list instead, because a value of spaces
# alone passes the guard and splits into nothing. A gate that runs nothing
# and succeeds is the failure this pair of checks exists to prevent.
#
# The list goes into an array before the loop reads it. An unquoted string in a
# `for` list is split on spaces and then matched as a glob, so a name holding a
# glob character would be replaced by whatever it matched in the working
# directory. `read -r -a` splits on spaces and matches nothing.
#
# Usage:
#
#     TASKS='ruff-format-check ruff' \
#         .github/ci/scripts/run-python-ci-tool-tasks.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e` alone.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

: "${TASKS:?TASKS must name at least one poe task}"

read -r -a tasks <<< "$TASKS"

if [[ "${#tasks[@]}" -eq 0 ]]; then
  echo 'TASKS must name at least one poe task.' >&2
  exit 1
fi

for task in "${tasks[@]}"; do
  uv run poe "$task"
done
