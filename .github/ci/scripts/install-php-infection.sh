#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Infection install.
#
# Installs the Composer dependencies that the mutation tests of a PHP
# repository need. Infection runs the PHPUnit of `.github/ci/phpunit`.
#
# Usage:
#
#     .github/ci/scripts/install-php-infection.sh
# ---------------------------------------------------------------------------

# A bare `run:` block invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

for directory in . .github/ci/root-and-suggested .github/ci/phpunit .github/ci/infection; do
  if [[ -f "$directory/composer.json" ]]; then
    composer install --working-dir="$directory" --prefer-dist --no-progress --no-interaction \
      --ignore-platform-req=ext-openswoole
  fi
done
