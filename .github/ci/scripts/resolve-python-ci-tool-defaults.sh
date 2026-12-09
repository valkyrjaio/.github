#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Python CI tool defaults.
#
# Resolves what the job needs to run one Python CI tool and to report it: the
# CI directory, the poe tasks, the comment marker, and the failure comment.
#
# Reads TOOL, one of PATHS or SOURCE_PATHS, and GITHUB_OUTPUT from the
# environment. CI_DIRECTORY overrides the tool's own CI directory, and it is
# optional.
#
# Writes ci-directory, tasks, marker, and comment to GITHUB_OUTPUT.
#
# TOOL, PATHS, and SOURCE_PATHS carry no `:?` guard. The case below fails on an
# unknown or empty TOOL, and it prints the value it got with the values it
# accepts. The check under the case fails when PATHS and SOURCE_PATHS are both
# empty. That message names the `paths` and `source-paths` inputs, which is what
# a caller gives, rather than the environment variable a guard would name.
#
# Usage:
#
#     GITHUB_OUTPUT=/dev/stdout TOOL=ruff SOURCE_PATHS='src/**/*.py' \
#         .github/ci/scripts/resolve-python-ci-tool-defaults.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e` alone.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

# DIR is the tool's CI directory, TASKS the poe tasks to run in order,
# and COMMENT the PR comment posted when the tool fails.
case "$TOOL" in
  bandit)
    DIR='bandit'; TASKS='bandit'
    # shellcheck disable=SC2016 # The backticks are Markdown, not a command substitution.
    COMMENT='Bandit failed. Please run `uv run poe bandit` locally, fix all the issues, and commit the changes.'
    ;;
  import-linter)
    DIR='importlinter'; TASKS='import-linter'
    # shellcheck disable=SC2016 # The backticks are Markdown, not a command substitution.
    COMMENT='import-linter failed. Please run `uv run poe import-linter` locally, fix all the issues, and commit the changes.'
    ;;
  mypy)
    DIR='mypy'; TASKS='mypy'
    # shellcheck disable=SC2016 # The backticks are Markdown, not a command substitution.
    COMMENT='mypy failed. Please run `uv run poe mypy` locally, fix all the issues, and commit the changes.'
    ;;
  ruff)
    DIR='ruff'; TASKS='ruff-format-check ruff'
    # shellcheck disable=SC2016 # The backticks are Markdown, not a command substitution.
    COMMENT='Ruff failed. Please run `uv run poe ruff-format` and `uv run poe ruff` locally, fix all the issues, and commit the changes.'
    ;;
  *)
    echo "Unknown tool '$TOOL'."
    echo "Expected one of: bandit, import-linter, mypy, ruff."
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
  echo "tasks=$TASKS"
  echo "marker=$TOOL"
  echo "comment=$COMMENT"
} >> "$GITHUB_OUTPUT"
