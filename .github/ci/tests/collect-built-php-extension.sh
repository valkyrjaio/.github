#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Tests of collect-built-php-extension.sh.
#
# Usage:
#
#     .github/ci/tests/collect-built-php-extension.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$SCRIPT_DIR/../scripts/collect-built-php-extension.sh"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
failures=0

mkdir "$work/bin"

# A double of PHP: it reports the loaded version and the extension directory, and it fails for
# any other code.
cat > "$work/bin/php" <<'FAKE'
#!/usr/bin/env bash
case "$2" in
  'echo phpversion("openswoole");') printf '%s' "$FAKE_LOADED" ;;
  'echo ini_get("extension_dir");') printf '%s' "$FAKE_DIRECTORY" ;;
  *) exit 2 ;;
esac
FAKE
chmod +x "$work/bin/php"

# expect <name> <expected> <actual>
expect() {
  local name="$1"
  local expected="$2"
  local actual="$3"

  if [[ "$actual" == "$expected" ]]; then
    echo "ok: $name"
    return
  fi

  echo "FAILED: $name"
  printf '  got %q, expected %q\n' "$actual" "$expected"
  failures=$((failures + 1))
}

mkdir "$work/extensions"
echo 'built' > "$work/extensions/openswoole.so"

# collect <loaded version> <extension directory>
#
# Prints the exit status, and then the outputs.
collect() {
  local status=0

  : > "$work/output"
  rm -rf "$work/cache"
  env PATH="$work/bin:$PATH" GITHUB_OUTPUT="$work/output" CACHE_PATH="$work/cache" VERSION=26.11.1 \
    FAKE_LOADED="$1" FAKE_DIRECTORY="$2" \
    "$SCRIPT" > /dev/null 2>&1 || status=$?
  echo "$status"
  cat "$work/output"
}

expect 'the collection of the built version' '0
collected=true' "$(collect '26.11.1' "$work/extensions")"
expect 'the collected extension' 'built' "$(<"$work/cache/openswoole.so")"
expect 'the collected directory' "$work/extensions" "$(<"$work/cache/extension-dir")"
expect 'no collection of another version' '0' "$(collect '26.11.0' "$work/extensions")"
expect 'no collection when PHP loads none' '0' "$(collect '' "$work/extensions")"
expect 'no collection without the file' '0' "$(collect '26.11.1' "$work/missing")"

if [[ "$failures" -gt 0 ]]; then
  echo "$failures cases failed."
  exit 1
fi
