#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Version branch gate.
#
# Fails the run when the major version branch is already there, so that a run
# cannot cut a branch over one that holds work.
#
# Reads REPOSITORY, BRANCH and GH_TOKEN from the environment. REPOSITORY names
# the repository the branch belongs to, in `owner/name` form.
#
# Usage:
#
#     .github/ci/scripts/check-version-branch-absent.sh
# ---------------------------------------------------------------------------

# The `run-script` action invokes this script, so it sets `set -euo pipefail`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -euo pipefail

# An empty value reads as a free branch: `repos//branches/26.x` answers HTTP 404, which this
# script takes as "no such branch". `set -u` catches an unset variable and not an empty one.
: "${REPOSITORY:?REPOSITORY must name the repository the branch belongs to}"
: "${BRANCH:?BRANCH must name the branch to check}"

if ERR=$(gh api "repos/${REPOSITORY}/branches/${BRANCH}" --silent 2>&1 >/dev/null); then
  echo "Major version branch '$BRANCH' already exists! Aborting."

  exit 1
fi

# Warning: read the message, never the exit status alone. `gh` exits 1 for an absent branch and
# for a missing token, a permission error and a network error. Only a definite 404 means the
# branch is free. Every other answer says nothing about it, so the gate stops instead of creating
# a branch over one that may exist.
if [[ "$ERR" != *"HTTP 404"* ]]; then
  echo "Could not read the branches of $REPOSITORY: ${ERR:-no message}" >&2

  exit 1
fi

echo "Branch '$BRANCH' does not exist. Proceeding."
