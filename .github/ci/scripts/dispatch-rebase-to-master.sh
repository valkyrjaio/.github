#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Rebase dispatch across the organization.
#
# Builds the argument list for `rebase-all-to-master.sh` and runs it. An empty
# DRY_RUN or ONLY_REPO leaves its option out, so the tool keeps its own default.
#
# Reads DRY_RUN and ONLY_REPO from the environment, and runs from the checkout
# of this repository that holds `scripts/rebase-all-to-master.sh`.
#
# Usage:
#
#     GH_TOKEN=... ORG=valkyrjaio DRY_RUN=true ONLY_REPO=valkyrja \
#       .github/ci/scripts/dispatch-rebase-to-master.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

ARGS=()

if [[ "$DRY_RUN" == 'true' ]]; then
  ARGS+=(--dry-run)
fi

if [[ -n "$ONLY_REPO" ]]; then
  ARGS+=(--repo "$ONLY_REPO")
fi

bash scripts/rebase-all-to-master.sh "${ARGS[@]}"
