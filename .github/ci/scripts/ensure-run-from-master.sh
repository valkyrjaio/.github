#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Master branch gate.
#
# Fails the run unless it starts from master. A major version branch is cut
# from master, so a run that starts anywhere else cuts it from the wrong
# commit.
#
# Reads BRANCH from the environment.
#
# Usage:
#
#     .github/ci/scripts/ensure-run-from-master.sh
# ---------------------------------------------------------------------------

# The `run-script` action invokes this script, so it sets `set -euo pipefail`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -euo pipefail

if [[ "$BRANCH" != "master" ]]; then
  echo "New major release version branches must be created from master."
  exit 1
fi
echo "Using master. Proceed."
