#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Collection of the built OpenSwoole extension for the cache.
#
# Copies the extension that PHP loads, and the name of the directory it comes
# from, to CACHE_PATH. Collects nothing when PHP loads another version than the
# cache key names, or loads none.
#
# Reads CACHE_PATH, VERSION, and GITHUB_OUTPUT from the environment.
#
# Writes collected=true to GITHUB_OUTPUT when the cache path is complete.
#
# Usage:
#
#     GITHUB_OUTPUT=/dev/stdout CACHE_PATH=/tmp/php-openswoole VERSION=26.11.1 \
#         .github/ci/scripts/collect-built-php-extension.sh
# ---------------------------------------------------------------------------

# A composite action step invokes this script, so it sets `set -euo pipefail`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -euo pipefail

: "${GITHUB_OUTPUT:?GITHUB_OUTPUT must name the file that takes the step outputs}"
: "${CACHE_PATH:?CACHE_PATH must name the directory that the cache holds}"
: "${VERSION:?VERSION must name the version in the cache key}"

loaded="$(php -r 'echo phpversion("openswoole");')"

if [[ "$loaded" != "$VERSION" ]]; then
  echo "PHP loads the version '$loaded', and the key names $VERSION, so this run saves nothing."
  exit 0
fi

directory="$(php -r 'echo ini_get("extension_dir");')"

if [[ ! -f "$directory/openswoole.so" ]]; then
  echo "$directory holds no openswoole.so, so this run saves nothing."
  exit 0
fi

mkdir -p "$CACHE_PATH"
cp "$directory/openswoole.so" "$CACHE_PATH/openswoole.so"
printf '%s\n' "$directory" > "$CACHE_PATH/extension-dir"

echo 'collected=true' >> "$GITHUB_OUTPUT"
