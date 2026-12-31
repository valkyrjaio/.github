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
# Builds the argument list for `rebase-all-to-master.sh` and runs it. A DRY_RUN
# that is not `true` leaves `--dry-run` out, and an empty ONLY_REPO leaves
# `--repo` out, so the tool keeps its own default for each.
#
# Reads GH_TOKEN, ORG, DRY_RUN and ONLY_REPO from the environment. The tool
# reads GH_TOKEN and ORG itself.
#
# Usage:
#
#     GH_TOKEN=... ORG=valkyrjaio DRY_RUN=true ONLY_REPO=valkyrja \
#       .github/ci/scripts/dispatch-rebase-to-master.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

# The caller runs this script from the workspace root, so the tool is found through
# `BASH_SOURCE` rather than the working directory.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

ARGS=()

if [[ "$DRY_RUN" == 'true' ]]; then
  ARGS+=(--dry-run)
fi

if [[ -n "$ONLY_REPO" ]]; then
  ARGS+=(--repo "$ONLY_REPO")
fi

"$SCRIPT_DIR/../../../scripts/rebase-all-to-master.sh" "${ARGS[@]}"
