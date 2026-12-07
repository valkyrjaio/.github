#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Outdated npm dependency check.
#
# The `npm` command reads the manifest of the current directory, and the caller
# sets that with `working-directory`, so a matrix leg checks its own package.
#
# Reads MAJOR_RELEASE, which says whether a major upgrade blocks the run, and
# NAME, which names the package a matrix leg checks.
#
# Usage, from the package's own directory:
#
#     MAJOR_RELEASE=false NAME=Vitest \
#         /path/to/.github/ci/scripts/check-outdated-ts-dependencies.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e` alone.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

# `npm outdated` ends with status 1 once it finds an outdated package, which is
# an answer this check asks for rather than a failure, so `|| true` keeps
# `set -e` from ending the script on the ordinary case. The verdict reads stdout
# alone, and the redirect drops whatever npm writes to stderr along with it.
outdated=$(npm outdated --json 2>/dev/null || true)

if [[ -z "$outdated" ]] || [[ "$outdated" == "{}" ]]; then
  echo "All $NAME dependencies are up to date."
  exit 0
fi

if [[ "$MAJOR_RELEASE" == "true" ]]; then
  # Major version branch: every dependency must be at its latest
  # version, including major (out-of-range) updates.
  blocking=$(echo "$outdated" | jq -r 'to_entries[] | select(.value.current != .value.latest) | .key')
  message="npm dependencies (including major versions) must be updated before creating a major version branch."
else
  # Release: only in-range minor/patch updates are required; a major
  # update outside the current semver range does not block a release.
  blocking=$(echo "$outdated" | jq -r 'to_entries[] | select(.value.current != .value.wanted) | .key')
  message="npm dependencies must be updated before releasing."
fi

if [[ -n "$blocking" ]]; then
  # The same report in the form a person reads. `npm outdated` ends with
  # status 1 on the package this leg reports, so `|| true` is needed here for
  # the reason it is needed above.
  npm outdated || true
  echo ""
  echo "$message"
  exit 1
fi

echo "All $NAME dependencies are up to date for this context."
