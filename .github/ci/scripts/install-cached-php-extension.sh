#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Installation of the OpenSwoole extension that the cache holds.
#
# Copies the extension to PHP's extension directory, where
# `shivammathur/setup-php` finds it and enables it. Installs nothing when the
# cached files are incomplete, and that action then builds the extension.
#
# Reads CACHE_PATH from the environment.
#
# Usage:
#
#     CACHE_PATH=/tmp/php-openswoole \
#         .github/ci/scripts/install-cached-php-extension.sh
# ---------------------------------------------------------------------------

# A composite action step invokes this script, so it sets `set -euo pipefail`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -euo pipefail

: "${CACHE_PATH:?CACHE_PATH must name the directory that the cache holds}"

if [[ ! -f "$CACHE_PATH/openswoole.so" || ! -f "$CACHE_PATH/extension-dir" ]]; then
  echo 'The cache holds no complete extension, so PHP builds it.'
  exit 0
fi

directory="$(<"$CACHE_PATH/extension-dir")"

# The name ends with the API version of PHP, and a build for another API version does not load
if [[ ! "$directory" =~ ^/usr/lib/php/[0-9]+$ ]]; then
  echo "'$directory' is no extension directory of PHP, so PHP builds the extension."
  exit 0
fi

sudo install -D -m 0644 "$CACHE_PATH/openswoole.so" "$directory/openswoole.so"

echo "The cached extension is in $directory."
