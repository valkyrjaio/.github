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
# Reads GH_TOKEN and VERSION from the environment. VERSION carries the v prefix.
#
# Usage:
#
#     uses: ./dot-github/.github/actions/run-script
#     with:
#       script: check-version-tag-absent.sh
#       expected-ref: ${{ job.workflow_sha }}
# ---------------------------------------------------------------------------

set -euo pipefail

if gh release view "$VERSION" --json tagName >/dev/null 2>&1; then
  echo "Version $VERSION already exists! Aborting."

  exit 1
fi

echo "Version $VERSION does not exist. Proceeding."
