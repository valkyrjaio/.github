#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Test vector checkout.
#
# Clones the architecture repository at the revision that a repository pins in
# the `vectors` key of its `parity.json`, and exports the clone's path as
# VALKYRJA_VECTORS_PATH for the steps that follow. A repository without a
# `parity.json` consumes no vectors, and the script does nothing.
#
# The pin is a full commit SHA, so every run of one commit of the repository
# tests against the same vectors. GitHub serves a commit by its SHA only while
# a branch or a tag reaches the commit, so a pin names a commit on a version
# branch of the architecture repository.
#
# Reads GITHUB_ENV and RUNNER_TEMP from the environment.
#
# Usage:
#
#     .github/ci/scripts/checkout-test-vectors.sh
# ---------------------------------------------------------------------------

# The `run-script` action invokes this script, so it sets `set -euo pipefail`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -euo pipefail

: "${GITHUB_ENV:?GITHUB_ENV must name the file that exports a variable to later steps}"
: "${RUNNER_TEMP:?RUNNER_TEMP must name the directory for the checkout}"

ARCHITECTURE_REPOSITORY='https://github.com/valkyrjaio/architecture.git'
MANIFEST='parity.json'

if [[ ! -f "$MANIFEST" ]]; then
  echo "The repository has no $MANIFEST, so it consumes no test vectors."
  exit 0
fi

pin="$(jq -r '.vectors // empty' "$MANIFEST")"

if [[ ! "$pin" =~ ^[0-9a-f]{40}$ ]]; then
  echo "The vectors key of $MANIFEST must hold a full commit SHA, and it holds '$pin'." >&2
  exit 1
fi

destination="$RUNNER_TEMP/architecture-vectors"

# A fetch of one commit by its SHA reads no branch, so the pin holds after the branch moves past it.
git init --quiet "$destination"
git -C "$destination" fetch --quiet --depth 1 "$ARCHITECTURE_REPOSITORY" "$pin"
git -C "$destination" checkout --quiet FETCH_HEAD

echo "VALKYRJA_VECTORS_PATH=$destination" >> "$GITHUB_ENV"
echo "The tests read the vectors from the architecture repository at $pin."
