#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Go module build check.
#
# Tidies the module and builds every package, so a version branch does not
# carry a module path that no longer compiles.
#
# A repository that holds no Go file outside `vendor` has nothing to build, so
# the find below reports whether a package is there and the script says so
# rather than running the build.
#
# Warning: the find must not pipe into `head`. A pipeline there takes the else
# branch once the output fills the pipe buffer, because `head` exits and `find`
# dies on SIGPIPE, and a shell with `pipefail` then reads the whole pipeline as
# a failure. `-print -quit` stops at the first match and carries no such risk.
#
# The script runs from the repository root, where `go.mod` is. It reads no
# variable of its own.
#
# The find skips `dot-github`, which holds the CI scripts rather than the
# repository's own code. Keep the skip: without it a Go file added to the CI
# scripts makes this step run the build for a repository that has no Go code.
#
# Usage:
#
#     .github/ci/scripts/verify-go-module-builds.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

go mod tidy

if [[ -n "$(find . -name '*.go' -not -path '*/vendor/*' -not -path './dot-github/*' -print -quit)" ]]; then
  go build ./...
else
  echo "No Go packages to build."
fi
