#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# pyproject version update.
#
# Writes the release version into `pyproject.toml`, and then refreshes
# `uv.lock`. The address `0,/^version = .*/` stops at the first match, so the
# version of a dependency keeps its own value.
#
# Warning: `uv.lock` records the project's own version, so the `sed` below
# leaves the lock one version behind. Every later `uv run` rewrites the lock, so
# a developer finds a dirty tree on a clean checkout, and the drift grows by one
# version on every release. `uv lock` keeps every version the lock holds
# already, because only `--upgrade` moves a dependency: the version of this
# project is the only value that changes.
#
# Reads VERSION from the environment, and runs in the checkout it updates.
#
# Usage:
#
#     VERSION=26.1.0 \
#       dot-github/.github/ci/scripts/update-pyproject-version.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

sed -i -E "0,/^version = .*/s//version = \"$VERSION\"/" pyproject.toml

uv lock
