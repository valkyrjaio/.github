#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Tests of run-php-ci-tool.sh.
#
# Usage:
#
#     .github/ci/tests/run-php-ci-tool.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$SCRIPT_DIR/../scripts/run-php-ci-tool.sh"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
failures=0

# A double of Composer: it writes to both streams, and it ends with FAKE_STATUS.
cat > "$work/composer" <<'FAKE'
#!/usr/bin/env bash
echo "ran $1"
echo 'a statistic' >&2
exit "$FAKE_STATUS"
FAKE
chmod +x "$work/composer"

# check <name> <exit status of the tool>
check() {
  local name="$1"
  local expected_status="$2"
  local expected=$'ran psalm\na statistic'
  local status=0
  local output

  output="$(PATH="$work:$PATH" FAKE_STATUS="$expected_status" RUN_SCRIPT='psalm' TOOL_OUTPUT="$work/tool.log" "$SCRIPT")" || status=$?

  if [[ "$status" == "$expected_status" && "$output" == "$expected" && "$(<"$work/tool.log")" == "$expected" ]]; then
    echo "ok: $name"
    return
  fi

  echo "FAILED: $name"
  printf '  status %q, expected %q\n' "$status" "$expected_status"
  printf '  output %q, copy %q, expected %q\n' "$output" "$(<"$work/tool.log")" "$expected"
  failures=$((failures + 1))
}

check 'a tool that passes' 0
check 'a tool that fails keeps its status' 2

if PATH="$work:$PATH" FAKE_STATUS=0 RUN_SCRIPT='psalm' TOOL_OUTPUT="$work/missing/tool.log" "$SCRIPT" > "$work/log" 2>&1; then
  echo 'FAILED: a copy that cannot be written'
  failures=$((failures + 1))
else
  echo 'ok: a copy that cannot be written'
fi

if [[ "$failures" -gt 0 ]]; then
  echo "$failures cases failed."
  exit 1
fi
