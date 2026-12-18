#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Go module path major version.
#
# Moves the module directive and every import of it to the new major version.
# Go's semantic import versioning requires any major version of 2 or more to
# encode the major in the module path. A tag of v$VERSION.0.0 against a module
# that still declares the previous major is rejected at `go get` time, so the
# directive and the imports move together.
#
# A module path that already names the new major is left alone, and the script
# reports that and stops.
#
# Reads VERSION from the environment, and fails the step when a caller leaves
# it unset. The script runs from the repository root, where `go.mod` is.
#
# The grep skips `dot-github`, which holds the CI scripts rather than the
# repository's own code, so a Go file there is never rewritten.
#
# Usage:
#
#     .github/ci/scripts/update-go-module-path.sh
# ---------------------------------------------------------------------------

# The `run-script` action invokes this script, so it sets `set -euo pipefail`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -euo pipefail

: "${VERSION:?VERSION must name the new major version}"

OLD_PATH=$(awk '/^module /{print $2; exit}' go.mod)
BASE_PATH=$(printf '%s' "$OLD_PATH" | sed -E 's|/v[0-9]+$||')
NEW_PATH="$BASE_PATH/v$VERSION"

if [[ "$OLD_PATH" == "$NEW_PATH" ]]; then
  echo "Module path is already $NEW_PATH; nothing to rewrite."
  exit 0
fi

# Escape dots so the path matches literally rather than as a regex.
OLD_ESC=$(printf '%s' "$OLD_PATH" | sed 's|\.|\\.|g')

sed -i -E "s|^module .*|module $NEW_PATH|" go.mod

FILES=$(grep -rl --include='*.go' --exclude-dir=dot-github -- "$OLD_PATH" . || true)
if [[ -n "$FILES" ]]; then
  echo "$FILES" | xargs sed -i "s|$OLD_ESC|$NEW_PATH|g"
  echo "Rewrote imports in:"
  echo "$FILES"
else
  echo "No Go files import the module path."
fi

echo "Module path: $OLD_PATH -> $NEW_PATH"
