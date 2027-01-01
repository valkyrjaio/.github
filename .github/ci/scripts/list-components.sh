#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Component list.
#
# Lists each component directory of SOURCE_DIRECTORY that has a test, as a JSON
# array. A component that holds only contracts has no test, so a mutation run
# has nothing to do for it.
#
# Reads SOURCE_DIRECTORY, TEST_DIRECTORIES and GITHUB_OUTPUT from the
# environment. TEST_DIRECTORIES holds the directories that mirror the source,
# separated by spaces. Writes `components` and the `sha` of the checkout as step
# outputs.
#
# Usage:
#
#     .github/ci/scripts/list-components.sh
# ---------------------------------------------------------------------------

# A bare `run:` block invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

read -r -a mirrors <<< "$TEST_DIRECTORIES"

components=()

for directory in "$SOURCE_DIRECTORY"/*/; do
  component="$(basename "$directory")"

  for mirror in "${mirrors[@]}"; do
    if [[ -d "$mirror/$component" ]]; then
      components+=("$component")
      break
    fi
  done
done

if [[ "${#components[@]}" -eq 0 ]]; then
  echo "No component of $SOURCE_DIRECTORY has a test, so the directory is wrong."
  exit 1
fi

json="$(jq --compact-output --null-input '$ARGS.positional' --args "${components[@]}")"
sha="$(git rev-parse HEAD)"

echo "Testing ${#components[@]} components at $sha: ${components[*]}"

{
  echo "components=$json"
  echo "sha=$sha"
} >> "$GITHUB_OUTPUT"
