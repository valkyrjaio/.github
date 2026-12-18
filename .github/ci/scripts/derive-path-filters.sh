#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Path filter derivation.
#
# Writes the `dorny/paths-filter` spec that gates the expensive steps of a job.
# Every workflow with a path filter needs the same spec. This script derives it
# once, so one correction reaches all of them.
#
# Both keys share the CI config that decides the tool's behavior, and `files`
# adds the test vector pin and the repository's own sources on top. `ci`
# controls whether the base-branch CI directory is restored, and `files`
# whether the expensive steps run at all.
#
# A spec with no source glob matches only a change to the CI config. A pull
# request that changes sources alone would then skip every expensive step and
# report success. The script fails when no line holds a glob.
#
# A workflow that runs this script must gate the step on an empty `paths`. An
# empty SOURCE_PATHS then means the caller gave neither input, and this script
# holds that rule for every workflow with a path filter. The message names the
# `paths` and `source-paths` inputs, which is what a caller gives, rather than
# the environment variable a guard would name.
#
# Reads CI_DIR, SOURCE_PATHS, and GITHUB_OUTPUT from the environment.
# ADDITIONAL_DIR is optional, and a workflow that takes no
# `additional-directory` input leaves it unset.
#
# Usage:
#
#     CI_DIR=.github/ci/phpstan SOURCE_PATHS='src/**/*.php' \
#         .github/ci/scripts/derive-path-filters.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e` alone.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

: "${CI_DIR:?CI_DIR must name the CI directory}"

if [[ -z "$SOURCE_PATHS" ]]; then
  # shellcheck disable=SC2016 # The backticks are Markdown, not a command substitution.
  echo 'One of `paths` or `source-paths` is required.' >&2
  exit 1
fi

CONFIG=$(
  printf "  - '%s/**'\n" "$CI_DIR"
  if [[ -n "$ADDITIONAL_DIR" ]]; then
    printf "  - '%s/**'\n" "$ADDITIONAL_DIR"
  fi
  printf "  - '.github/workflows/ci.yml'\n"
)

GLOBS=$(
  printf '%s\n' "$SOURCE_PATHS" | while IFS= read -r glob; do
    glob=$(printf '%s' "$glob" | tr -d "\"'[:space:]")
    # `&& printf` would make an empty line the last command and, under `bash -e`,
    # fail the step. `source-paths` is a block scalar so it always ends in one.
    if [[ -n "$glob" ]]; then
      printf "  - '%s'\n" "$glob"
    fi
  done
)

if [[ -z "$GLOBS" ]]; then
  echo 'SOURCE_PATHS holds no glob. Give source-paths at least one line that holds a glob.' >&2
  exit 1
fi

{
  echo 'spec<<PATH_FILTERS_EOF'
  echo 'ci:'
  printf '%s\n' "$CONFIG"
  echo 'files:'
  printf '%s\n' "$CONFIG"
  # The test vector pin decides what a test suite checks. Every workflow with a path filter
  # reads this spec, so a change to the pin runs the gated steps of each of them.
  printf "  - 'parity.json'\n"
  printf '%s\n' "$GLOBS"
  echo 'PATH_FILTERS_EOF'
} >> "$GITHUB_OUTPUT"
