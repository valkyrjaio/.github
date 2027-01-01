#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Cache of the built OpenSwoole extension: its key and its path.
#
# The key holds the version of the extension, the version of PHP, and the
# version of the runner image, so a new version of any of them builds again.
# PECL names the newest stable version, which is the one that
# `shivammathur/setup-php` builds.
#
# Writes no key when the caller does not ask for OpenSwoole, when PECL does not
# answer, and when the runner names no image. The caller then uses no cache.
#
# Reads EXTENSIONS, PHP_VERSION, RUNNER_TEMP, and GITHUB_OUTPUT from the
# environment, and ImageOS and ImageVersion, which a GitHub runner sets.
#
# Writes key, path, and version to GITHUB_OUTPUT.
#
# Usage:
#
#     GITHUB_OUTPUT=/dev/stdout RUNNER_TEMP=/tmp PHP_VERSION=8.4 EXTENSIONS=openswoole \
#         ImageOS=ubuntu26 ImageVersion=20261220.41 \
#         .github/ci/scripts/resolve-php-extension-cache.sh
# ---------------------------------------------------------------------------

# A composite action step invokes this script, so it sets `set -euo pipefail`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -euo pipefail

: "${GITHUB_OUTPUT:?GITHUB_OUTPUT must name the file that takes the step outputs}"
: "${RUNNER_TEMP:?RUNNER_TEMP must name the directory for the cached files}"
: "${PHP_VERSION:?PHP_VERSION must name the PHP version to install}"

extensions=",${EXTENSIONS:-},"
extensions="${extensions//[[:space:]]/}"

if [[ "$extensions" != *',openswoole,'* ]]; then
  echo 'The caller asks for no extension that PHP must build.'
  exit 0
fi

if [[ -z "${ImageOS:-}" || -z "${ImageVersion:-}" ]]; then
  echo 'The runner names no image, so the build has no safe cache key.'
  exit 0
fi

if ! version="$(curl --fail --silent --show-error --max-time 10 --retry 2 https://pecl.php.net/rest/r/openswoole/stable.txt)"; then
  echo 'PECL did not name the newest version, so this run uses no cache.'
  exit 0
fi

if [[ ! "$version" =~ ^[0-9]+(\.[0-9]+)+$ ]]; then
  echo "PECL named '$version', which is no version, so this run uses no cache."
  exit 0
fi

{
  echo "key=php-openswoole-$version-php-$PHP_VERSION-$ImageOS-$ImageVersion-$(uname -m)"
  echo "path=$RUNNER_TEMP/php-openswoole"
  echo "version=$version"
} >> "$GITHUB_OUTPUT"
