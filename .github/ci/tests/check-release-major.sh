#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Tests of check-release-major.sh, with a `gh` that gives a prepared answer.
#
# Usage:
#
#     .github/ci/tests/check-release-major.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$SCRIPT_DIR/../scripts/check-release-major.sh"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
failures=0

mkdir "$work/bin"
cat > "$work/bin/gh" << 'GH'
#!/usr/bin/env bash
printf '%s\n' "$2" > "$GH_REQUEST"

if [[ -n "$GH_ERROR" ]]; then
  # `gh` prints the body of an error on stdout, and the status on stderr.
  echo '{"message":"Error"}'
  echo "$GH_ERROR" >&2
  exit 1
fi

printf '%s' "$GH_ANSWER"
GH
chmod +x "$work/bin/gh"

# check <name> <expected status> <expected text> <branch> <version> <VERSION.md> [gh error]
check() {
  local name="$1"
  local expected_status="$2"
  local expected_text="$3"
  local request="repos/valkyrjaio/example/contents/VERSION.md?ref=$4"
  local status=0
  local output

  : > "$work/request"

  output="$(PATH="$work/bin:$PATH" GH_REQUEST="$work/request" GH_ANSWER="$6" GH_ERROR="${7:-}" \
    GITHUB_REPOSITORY=valkyrjaio/example BRANCH="$4" VERSION="$5" "$SCRIPT" 2>&1)" || status=$?

  if [[ "$status" -eq "$expected_status" && "$output" == *"$expected_text"* \
    && "$(cat "$work/request")" == "$request" ]]; then
    echo "ok: $name"
    return
  fi

  echo "FAILED: $name"
  printf '  status %s, expected %s\n  request: %s\n  output: %s\n' \
    "$status" "$expected_status" "$(cat "$work/request")" "$output"
  failures=$((failures + 1))
}

check 'a lower major stops' 1 'Release from the branch of major version 27' 26.x 26.0.0 $'27.0.0\n'
check 'a lower major of one digit less stops' 1 'Aborting' 9.x 9.0.0 $'10.0.0\n'
check 'an equal major passes' 0 'Proceeding' 26.x 26.14.4 $'26.14.3\n'
check 'an equal major with a lower minor passes' 0 'Proceeding' 26.x 26.0.1 $'26.14.3\n'
check 'a yearly release passes' 0 'Proceeding' 27.x 27.0.0 $'26.13.9\n'
check 'a release candidate from master passes' 0 'Proceeding' master 27.0.0-RC1 $'26.13.9\n'
check 'the next release candidate passes' 0 'Proceeding' master 27.0.0-RC2 $'27.0.0-RC1\n'
check 'a first release at the major of the file passes' 0 'Proceeding' 27.x 27.0.0 $'27.0.0\n'
check 'a v prefix is read' 1 'Aborting' 26.x 26.0.0 $'v27.0.0\n'
check 'a file with no newline is read' 1 'Aborting' 26.x 26.0.0 '27.0.0'
check 'no VERSION.md passes' 0 'has no VERSION.md' 26.x 26.0.0 '' 'gh: Not Found (HTTP 404)'
check 'a refused read stops' 1 'Could not read VERSION.md' 26.x 26.0.0 '' 'gh: Forbidden (HTTP 403)'
check 'a network error stops' 1 'Could not read VERSION.md' 26.x 26.0.0 '' 'error connecting to api.github.com'
check 'an empty VERSION.md stops' 1 'holds no version' 26.x 26.0.0 ''
check 'a VERSION.md with no version stops' 1 'holds no version' 26.x 26.0.0 $'unreleased\n'
check 'a computed version with no major stops' 1 'has no major version' 26.x latest $'26.0.0\n'

if [[ "$failures" -gt 0 ]]; then
  echo "$failures cases failed."
  exit 1
fi
