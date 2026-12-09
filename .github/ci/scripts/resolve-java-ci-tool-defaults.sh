#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Java CI tool defaults.
#
# Resolves what the job needs to run one Java CI tool and to report it: the CI
# directory, the Gradle task, and the failure comment. The job builds the
# comment marker from its own input, so this script writes none.
#
# Reads TOOL, one of PATHS or SOURCE_PATHS, and GITHUB_OUTPUT from the
# environment. CI_DIRECTORY overrides the tool's own CI directory, and it is
# optional.
#
# Writes ci-directory, task, and comment to GITHUB_OUTPUT.
#
# TOOL, PATHS, and SOURCE_PATHS carry no `:?` guard. The case below fails on an
# unknown or empty TOOL, and it prints the value it got with the values it
# accepts. The check under the case fails when PATHS and SOURCE_PATHS are both
# empty. That message names the `paths` and `source-paths` inputs, which is what
# a caller gives, rather than the environment variable a guard would name.
#
# Usage:
#
#     GITHUB_OUTPUT=/dev/stdout TOOL=spotless SOURCE_PATHS='src/**/*.java' \
#         .github/ci/scripts/resolve-java-ci-tool-defaults.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e` alone.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

# TASK is the Gradle task to run and COMMENT the PR comment posted when
# the tool fails. CI_DIR is resolved first so a comment can name it.
CI_DIR="${CI_DIRECTORY:-.github/ci/$TOOL}"

case "$TOOL" in
  archunit)
    TASK='test'
    COMMENT='ArchUnit failed. Please fix the architecture violations locally and commit the changes.'
    ;;
  errorprone)
    TASK='compileJava'
    COMMENT='ErrorProne failed. Please fix all the issues locally and commit the changes.'
    ;;
  spotbugs)
    TASK='spotbugsMain'
    COMMENT="SpotBugs failed. Please fix all the issues locally and commit the changes. To suppress a known false positive, add a \`<Match>\` entry to \`$CI_DIR/spotbugs-exclude.xml\`."
    ;;
  spotless)
    TASK='spotlessCheck'
    COMMENT="Spotless check failed. Please run \`gradle spotlessApply\` locally in \`$CI_DIR\` and commit the changes."
    ;;
  *)
    echo "Unknown tool '$TOOL'."
    echo "Expected one of: archunit, errorprone, spotbugs, spotless."
    exit 1
    ;;
esac

if [[ -z "$PATHS" ]] && [[ -z "$SOURCE_PATHS" ]]; then
  # shellcheck disable=SC2016 # The backticks are Markdown, not a command substitution.
  echo 'One of `paths` or `source-paths` is required.'
  exit 1
fi

{
  echo "ci-directory=$CI_DIR"
  echo "task=$TASK"
  echo "comment=$COMMENT"
} >> "$GITHUB_OUTPUT"
