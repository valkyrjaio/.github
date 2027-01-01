#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Release major check.
#
# Stops a release whose major version is lower than the one in the VERSION.md
# of its branch. A package can start at a later year than its version branch,
# and the release takes its number from the name of the branch.
#
# Reads GH_TOKEN, GITHUB_REPOSITORY, BRANCH and VERSION from the environment.
# VERSION carries no v prefix. A branch with no VERSION.md passes.
#
# Usage:
#
#     GH_TOKEN=... GITHUB_REPOSITORY=owner/name BRANCH=26.x VERSION=26.1.0 \
#         .github/ci/scripts/check-release-major.sh
# ---------------------------------------------------------------------------

# A composite action step invokes this script, so it sets `set -euo pipefail`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -euo pipefail

: "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY must name the repository the release belongs to}"
: "${BRANCH:?BRANCH must name the branch the release runs from}"
: "${VERSION:?VERSION must hold the computed version}"

errors="$(mktemp)"
trap 'rm -f "$errors"' EXIT

if ! current=$(gh api "repos/$GITHUB_REPOSITORY/contents/VERSION.md?ref=$BRANCH" \
  -H 'Accept: application/vnd.github.raw' 2> "$errors"); then
  # Warning: read the message, never the exit status alone. `gh` exits 1 for an absent file and
  # for a missing token, a permission error and a network error. Only a definite 404 means that
  # the branch has no VERSION.md.
  if [[ "$(cat "$errors")" == *"HTTP 404"* ]]; then
    echo "$BRANCH has no VERSION.md, so there is no major version to compare. Proceeding."

    exit 0
  fi

  echo "Could not read VERSION.md on $BRANCH: $(cat "$errors")" >&2

  exit 1
fi

if ! [[ "$current" =~ ^[[:space:]]*v?([0-9]+)\. ]]; then
  echo "VERSION.md on $BRANCH holds no version: '$current'. Aborting." >&2

  exit 1
fi

current_major="${BASH_REMATCH[1]}"

if ! [[ "$VERSION" =~ ^([0-9]+)\. ]]; then
  echo "The computed version '$VERSION' has no major version. Aborting." >&2

  exit 1
fi

major="${BASH_REMATCH[1]}"

# `10#` keeps a leading zero from making the number octal.
if ((10#$major < 10#$current_major)); then
  echo "This release would be v$VERSION, but VERSION.md on $BRANCH is at major version $current_major." >&2
  echo "Release from the branch of major version $current_major instead. Aborting." >&2

  exit 1
fi

echo "Major version $major is not lower than major version $current_major in VERSION.md. Proceeding."
