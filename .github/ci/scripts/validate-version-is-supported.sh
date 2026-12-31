#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Supported version gate.
#
# Fails the run when the new version does not match SUPPORTED_VERSIONS. An
# empty SUPPORTED_VERSIONS skips the check, so a repository that does not set
# the variable creates any version.
#
# SUPPORTED_VERSIONS holds a regular expression, so the match reads it
# unquoted. The first branch runs when the variable is empty, so the match
# reads a value that is set.
#
# Reads VERSION, BRANCH and SUPPORTED_VERSIONS from the environment.
#
# Usage:
#
#     .github/ci/scripts/validate-version-is-supported.sh
# ---------------------------------------------------------------------------

# The `run-script` action invokes this script, so it sets `set -euo pipefail`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -euo pipefail

if [[ -z "${SUPPORTED_VERSIONS:-}" ]]; then
  echo "SUPPORTED_VERSIONS not set; skipping version support check."
elif ! [[ "$VERSION" =~ $SUPPORTED_VERSIONS ]]; then
  echo "Cannot create $BRANCH: version $VERSION is not in the supported versions ($SUPPORTED_VERSIONS). Aborting."
  exit 1
else
  echo "Version $VERSION matches supported versions ($SUPPORTED_VERSIONS). Proceeding."
fi
