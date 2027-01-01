#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Tests of check-outdated-php-dependencies.sh.
#
# Usage:
#
#     .github/ci/tests/check-outdated-php-dependencies.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

check="$(dirname "$0")/../scripts/check-outdated-php-dependencies.sh"

# A script with no directory and a clean root lock file reproduced the false
# success. Keep both tools local to the test so it never updates a project.
jq() {
    printf '\n'
}

composer() {
    printf 'Nothing to modify in lock file\n'
}

export -f jq composer

expect_rejection() {
    local command="$1" name="$2" missing="$3" output

    if output=$(COMPOSER_COMMAND="$command" NAME="$name" bash "$check" 2>&1); then
        printf 'The check passed with an empty %s.\n' "$missing" >&2
        exit 1
    fi

    if [[ "$output" != *"$missing must name"* ]]; then
        printf 'Expected an error naming %s, got %s\n' "$missing" "$output" >&2
        exit 1
    fi
}

COMPOSER_COMMAND=root-check NAME=Root bash "$check"
expect_rejection '' PHPUnit COMPOSER_COMMAND
expect_rejection phpunit-outdated-check '' NAME
expect_rejection phpunit-outdated-check-major-release '' NAME
