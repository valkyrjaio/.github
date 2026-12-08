#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Go CI tool defaults.
#
# Resolves what the job needs to run one Go CI tool and to report it: the CI
# directory, the Make targets, the config files to restore from the base
# branch, the comment marker, and the failure comment.
#
# Reads TOOL, one of PATHS or SOURCE_PATHS, and GITHUB_OUTPUT from the
# environment. CI_DIRECTORY overrides the tool's own CI directory, and it is
# optional.
#
# Writes ci-directory, targets, extra-paths, marker, and comment to
# GITHUB_OUTPUT.
#
# TOOL, PATHS, and SOURCE_PATHS carry no `:?` guard. The case below fails on an
# unknown or empty TOOL, and it prints the value it got with the values it
# accepts. The check under the case fails when PATHS and SOURCE_PATHS are both
# empty. That message names the `paths` and `source-paths` inputs, which is what
# a caller gives, rather than the environment variable a guard would name.
#
# Usage:
#
#     GITHUB_OUTPUT=/dev/stdout TOOL=golangci-lint SOURCE_PATHS='**/*.go' \
#         .github/ci/scripts/resolve-go-ci-tool-defaults.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e` alone.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

# DIR is the tool's CI directory, TARGETS the Make targets to run in
# order, EXTRA_PATHS the config files that must be restored from the
# base branch alongside DIR, and COMMENT the PR comment on failure.
case "$TOOL" in
  golangci-lint)
    DIR='lint'; TARGETS='fmt-check lint'; EXTRA_PATHS='.golangci.yml Makefile'
    # shellcheck disable=SC2016 # The backticks are Markdown, not a command substitution.
    COMMENT='golangci-lint failed. Please run `make fmt` and `make lint` locally, fix all the issues, and commit the changes.'
    ;;
  *)
    echo "Unknown tool '$TOOL'."
    echo "Expected one of: golangci-lint."
    exit 1
    ;;
esac

if [[ -z "$PATHS" ]] && [[ -z "$SOURCE_PATHS" ]]; then
  # shellcheck disable=SC2016 # The backticks are Markdown, not a command substitution.
  echo 'One of `paths` or `source-paths` is required.'
  exit 1
fi

{
  echo "ci-directory=${CI_DIRECTORY:-.github/ci/$DIR}"
  echo "targets=$TARGETS"
  echo "extra-paths=$EXTRA_PATHS"
  echo "marker=$TOOL"
  echo "comment=$COMMENT"
} >> "$GITHUB_OUTPUT"
