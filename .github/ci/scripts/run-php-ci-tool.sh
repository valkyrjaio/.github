#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# PHP CI tool run.
#
# Runs the Composer script of one PHP CI tool, and keeps a copy of its output
# for a later step to read.
#
# Reads RUN_SCRIPT, the name of the Composer script, and TOOL_OUTPUT, the path
# of the copy, from the environment.
#
# Usage:
#
#     RUN_SCRIPT=psalm-stats TOOL_OUTPUT=/tmp/psalm.log \
#         .github/ci/scripts/run-php-ci-tool.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

: "${RUN_SCRIPT:?RUN_SCRIPT is required}"
: "${TOOL_OUTPUT:?TOOL_OUTPUT is required}"

composer "$RUN_SCRIPT" 2>&1 | tee "$TOOL_OUTPUT"

# The pipeline ends with the status of `tee`, so the status of the tool is read from its place.
exit "${PIPESTATUS[0]}"
