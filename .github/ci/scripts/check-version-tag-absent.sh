#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Version tag check.
#
# A release publishes a tag. This script stops the run when the repository
# already holds a release for the version that the run computed.
#
# Reads GH_TOKEN, GITHUB_REPOSITORY and VERSION from the environment. VERSION carries
# the v prefix.
#
# Usage:
#
#     GH_TOKEN=... GITHUB_REPOSITORY=owner/name VERSION=v26.1.0 \
#         .github/ci/scripts/check-version-tag-absent.sh
# ---------------------------------------------------------------------------

# A composite action step invokes this script, so it sets `set -euo pipefail`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -euo pipefail

# An empty value reads as a free version: `repos//releases/tags/v1` answers HTTP 404, which this
# script takes as "no such release". `set -u` catches an unset variable and not an empty one.
: "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY must name the repository the release belongs to}"
: "${VERSION:?VERSION must name the version to check, with its v prefix}"

if ERR=$(gh api "repos/${GITHUB_REPOSITORY}/releases/tags/${VERSION}" --silent 2>&1 >/dev/null); then
  echo "Version $VERSION already exists! Aborting."

  exit 1
fi

# Warning: read the message, never the exit status alone. `gh` exits 1 for an absent release and
# for a missing token, a permission error and a network error. Only a definite 404 means the
# version is free. Every other answer says nothing about the tag, so the gate stops instead of
# reporting a version that may already be published.
if [[ "$ERR" != *"HTTP 404"* ]]; then
  echo "Could not read the releases of $GITHUB_REPOSITORY: ${ERR:-no message}" >&2

  exit 1
fi

echo "Version $VERSION does not exist. Proceeding."
