#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Java example source copy.
#
# Copies each `*.example.java` file in the workspace to the name that the build
# reads, and keeps a file that is already there. A repository tracks the
# example and not the file the build reads, so the build needs the copy and the
# repository needs no generated file in its history.
#
# Reads no environment. The caller runs this script from the workspace root.
#
# `find` reports a directory it cannot read, and the `while` that reads its
# output succeeds whatever `find` did. `pipefail` is what fails the script on
# the `find` rather than on the `while`, so a tree the step could not search
# stops the job instead of passing it with some of the copies missing.
#
# The names cross the pipe as null-terminated records, because `read` without
# `-d ''` ends a name at a newline, and a newline is a legal character in one.
#
# Usage:
#
#     .github/ci/scripts/copy-java-example-sources.sh
# ---------------------------------------------------------------------------

# `run-script` invokes this script, so it sets `set -euo pipefail`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -euo pipefail

find . -name '*.example.java' -print0 | while IFS= read -r -d '' example; do
  target="${example%.example.java}.java"

  [[ -e "$target" ]] || cp "$example" "$target"
done
