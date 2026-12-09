#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# TypeScript CI tool defaults.
#
# Resolves what the job needs to run one TypeScript CI tool and to report it:
# the CI directory, the npm script, whether the repository's own dependencies
# are needed, the comment marker, and the failure comment.
#
# Reads TOOL, one of PATHS or SOURCE_PATHS, and GITHUB_OUTPUT from the
# environment. CI_DIRECTORY overrides the tool's own CI directory, and it is
# optional.
#
# Writes ci-directory, script, root-deps, marker, and comment to GITHUB_OUTPUT.
#
# TOOL, PATHS, and SOURCE_PATHS carry no `:?` guard. The case below fails on an
# unknown or empty TOOL, and it prints the value it got with the values it
# accepts. The check under the case fails when PATHS and SOURCE_PATHS are both
# empty. That message names the `paths` and `source-paths` inputs, which is what
# a caller gives, rather than the environment variable a guard would name.
#
# Usage:
#
#     GITHUB_OUTPUT=/dev/stdout TOOL=prettier SOURCE_PATHS='src/**/*.ts' \
#         .github/ci/scripts/resolve-ts-ci-tool-defaults.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e` alone.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

# SCRIPT is the npm script CI runs, ROOT_DEPS whether the repository's
# own dependencies are needed to run it, and COMMENT the PR comment
# posted when the tool fails.
case "$TOOL" in
  # Warning: this runs `eslint-check`, which never writes, and not `eslint`, which fixes.
  # A gate that fixes cannot fail on anything it can fix. ESLint rewrote the copyright
  # header of every file it read, reported each file as correct because the file and the
  # configuration then agreed, and exited 0. The repository stayed wrong and the gate
  # stayed green. `prettier-check` below is the same shape, for the same reason.
  eslint)
    SCRIPT='eslint-check'; ROOT_DEPS=1
    # shellcheck disable=SC2016 # The backticks are Markdown, not a command substitution.
    COMMENT='ESLint failed. Please run `npm run eslint` locally, fix all the issues, and commit the changes.'
    ;;
  prettier)
    SCRIPT='prettier-check'; ROOT_DEPS=0
    # shellcheck disable=SC2016 # The backticks are Markdown, not a command substitution.
    COMMENT='Prettier check failed. Please run `npm run prettier` locally, fix all the issues, and commit the changes.'
    ;;
  typescript)
    SCRIPT='typescript'; ROOT_DEPS=1
    # shellcheck disable=SC2016 # The backticks are Markdown, not a command substitution.
    COMMENT='TypeScript check failed. Please run `npm run typescript` locally, fix all the issues, and commit the changes.'
    ;;
  *)
    echo "Unknown tool '$TOOL'."
    echo "Expected one of: eslint, prettier, typescript."
    exit 1
    ;;
esac

if [[ -z "$PATHS" ]] && [[ -z "$SOURCE_PATHS" ]]; then
  # shellcheck disable=SC2016 # The backticks are Markdown, not a command substitution.
  echo 'One of `paths` or `source-paths` is required.'
  exit 1
fi

{
  echo "ci-directory=${CI_DIRECTORY:-.github/ci/$TOOL}"
  echo "script=$SCRIPT"
  echo "root-deps=$ROOT_DEPS"
  echo "marker=$TOOL"
  echo "comment=$COMMENT"
} >> "$GITHUB_OUTPUT"
