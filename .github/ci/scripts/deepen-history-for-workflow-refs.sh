#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# History deepening for the required workflow refs.
#
# Fetches the rest of the history when the checkout is shallow, so a later step
# can read the git history. `actions/checkout` fetches one commit, and only a
# repository that holds the workflow templates needs more than that.
#
# The script runs from the repository root. It reads no variable of its own.
#
# Usage:
#
#     dot-github/.github/ci/scripts/deepen-history-for-workflow-refs.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

if [[ "$(git rev-parse --is-shallow-repository)" == 'true' ]]; then
  git fetch --unshallow
fi
