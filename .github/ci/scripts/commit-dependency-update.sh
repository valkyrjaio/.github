#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Dependency update commit.
#
# Commits the update and pushes it to the pull request branch. A run that named
# a new branch creates it first.
#
# The script is language agnostic. Every language's dependency update commits
# and pushes the same way, so each one calls this rather than carrying a copy.
#
# Reads BRANCH and COMMIT_MESSAGE from the environment, and fails the step on
# the first one a caller leaves unset. COMMIT_MESSAGE is the whole message, and
# the commit message check wants the period that ends a branch commit.
#
# IS_NEW is optional, and only `true` creates the branch.
#
# ACTOR and ACTOR_ID name the commit's author, which is the account that
# triggered the run rather than the bot that commits it. Both come from the
# `github` context, and `git commit --author` rejects an empty ident.
#
# The push is `--force-with-lease`, so it refuses to overwrite a commit it has
# not fetched.
#
# Usage:
#
#     .github/ci/scripts/commit-dependency-update.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

: "${BRANCH:?BRANCH must name the pull request branch}"
: "${COMMIT_MESSAGE:?COMMIT_MESSAGE must hold the commit message}"

if [[ "${IS_NEW:-}" == "true" ]]; then
  git checkout -b "$BRANCH"
fi

git add -A
git commit \
  --author="$ACTOR <$ACTOR_ID+$ACTOR@users.noreply.github.com>" \
  -m "$COMMIT_MESSAGE"
git push --force-with-lease origin "$BRANCH"
