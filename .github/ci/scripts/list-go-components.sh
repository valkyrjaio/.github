#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Go component list.
#
# Lists each directory at the root of the checkout that holds a test, as a JSON
# array. The `vector` directory holds the test vector harness, which is test
# support and no component.
#
# Reads GITHUB_OUTPUT from the environment. Writes `components` and the `sha` of
# the checkout as step outputs.
# ---------------------------------------------------------------------------

# A bare `run:` block invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

json="$(
  git ls-files -- '*/*_test.go' ':!vector/' |
    cut -d / -f 1 | sort -u | jq --raw-input . | jq --compact-output --slurp .
)"

if [[ "$json" == '[]' ]]; then
  echo "No directory has a test, so the checkout is wrong."
  exit 1
fi

sha="$(git rev-parse HEAD)"

echo "Testing at $sha: $json"

{
  echo "components=$json"
  echo "sha=$sha"
} >> "$GITHUB_OUTPUT"
