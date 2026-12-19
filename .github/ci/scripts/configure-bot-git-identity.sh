#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Bot git identity.
#
# Names the app's bot account as the committer of the checkout this runs in, so
# a commit the workflow makes carries the bot rather than an empty identity. The
# address is the bot account's GitHub noreply address, which pairs the account's
# numeric id with its login, so GitHub maps the commit to the bot.
#
# The script is language agnostic. Every language's dependency update commits as
# the same bot, so each one calls this rather than carrying a copy.
#
# Reads APP_SLUG and BOT_USER_ID from the environment, and fails the step on the
# first one a caller leaves unset. APP_SLUG is the app's slug without the `[bot]`
# suffix, which this adds, and BOT_USER_ID is the bot account's numeric id.
#
# The identity is the checkout's own, not a global one, so it governs this run
# and leaves the runner's other checkouts alone.
#
# Usage:
#
#     dot-github/.github/ci/scripts/configure-bot-git-identity.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

: "${APP_SLUG:?APP_SLUG must name the app whose bot commits}"
: "${BOT_USER_ID:?BOT_USER_ID must hold the numeric id of the bot account}"

git config user.name "${APP_SLUG}[bot]"
git config user.email "${BOT_USER_ID}+${APP_SLUG}[bot]@users.noreply.github.com"
