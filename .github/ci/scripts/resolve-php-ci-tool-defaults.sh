#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# PHP CI tool defaults.
#
# Resolves what the job needs to run one PHP CI tool and to report it: the CI
# directory, the Composer script, the comment marker, and the failure comment.
#
# Reads TOOL, one of PATHS or SOURCE_PATHS, and GITHUB_OUTPUT from the
# environment. CI_DIRECTORY and RUN_SCRIPT override the tool's own defaults,
# and both are optional.
#
# Writes ci-directory, run-script, marker, and comment to GITHUB_OUTPUT.
#
# TOOL, PATHS, and SOURCE_PATHS carry no `:?` guard. The case below fails on an
# unknown or empty TOOL, and it prints the value it got with the values it
# accepts. The check under the case fails when PATHS and SOURCE_PATHS are both
# empty. That message names the `paths` and `source-paths` inputs, which is what
# a caller gives, rather than the environment variable a guard would name.
#
# Usage:
#
#     GITHUB_OUTPUT=/dev/stdout TOOL=phpstan SOURCE_PATHS='src/**/*.php' \
#         .github/ci/scripts/resolve-php-ci-tool-defaults.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e` alone.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

# LABEL is how the tool is addressed in the PR comment, SCRIPT the
# Composer script CI runs, FIX the one a developer runs locally, and
# FIXABLE whether that local run resolves the failure on its own.
case "$TOOL" in
  phparkitect)    LABEL='PHPArkitect';      SCRIPT='phparkitect';      FIX='phparkitect';    FIXABLE=0 ;;
  phpcodesniffer) LABEL='PHP Code Sniffer'; SCRIPT='phpcodesniffer';   FIX='phpcodesniffer'; FIXABLE=0 ;;
  phpcsfixer)     LABEL='PHP CS Fixer';     SCRIPT='phpcsfixer-check'; FIX='phpcsfixer';     FIXABLE=1 ;;
  phpstan)        LABEL='PHPStan';          SCRIPT='phpstan';          FIX='phpstan';        FIXABLE=0 ;;
  psalm)          LABEL='Psalm';            SCRIPT='psalm';            FIX='psalm';          FIXABLE=0 ;;
  rector)         LABEL='Rector';           SCRIPT='rector-check';     FIX='rector';         FIXABLE=1 ;;
  *)
    echo "Unknown tool '$TOOL'."
    echo "Expected one of: phparkitect, phpcodesniffer, phpcsfixer, phpstan, psalm, rector."
    exit 1
    ;;
esac

if [[ "$FIXABLE" -eq 1 ]]; then
  REMEDY="Please run \`composer $FIX\` locally and commit the changes."
else
  REMEDY="Please run \`composer $FIX\` locally, fix all the issues, and commit the changes."
fi

if [[ -z "$PATHS" ]] && [[ -z "$SOURCE_PATHS" ]]; then
  # shellcheck disable=SC2016 # The backticks are Markdown, not a command substitution.
  echo 'One of `paths` or `source-paths` is required.'
  exit 1
fi

{
  echo "ci-directory=${CI_DIRECTORY:-.github/ci/$TOOL}"
  echo "run-script=${RUN_SCRIPT:-$SCRIPT}"
  echo "marker=$TOOL"
  echo "comment=$LABEL failed. $REMEDY"
} >> "$GITHUB_OUTPUT"
