#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# PHP component list.
#
# Lists each component directory of SOURCE_DIRECTORY that has a unit or a
# functional test, as a JSON array. A component that holds only contracts has
# no test, so a mutation run has nothing to do for it.
#
# Reads SOURCE_DIRECTORY and GITHUB_OUTPUT from the environment. Writes
# `components` and the `sha` of the checkout as step outputs.
#
# Usage:
#
#     .github/ci/scripts/list-php-components.sh
# ---------------------------------------------------------------------------

# A bare `run:` block invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

components=()

for directory in "$SOURCE_DIRECTORY"/*/; do
  component="$(basename "$directory")"

  if [[ -d "tests/Tests/Unit/$component" || -d "tests/Tests/Functional/$component" ]]; then
    components+=("$component")
  fi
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
