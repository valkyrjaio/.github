#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Tests of install-cached-php-extension.sh.
#
# Usage:
#
#     .github/ci/tests/install-cached-php-extension.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$SCRIPT_DIR/../scripts/install-cached-php-extension.sh"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
failures=0

mkdir "$work/bin"

# A double of sudo: it records the command and runs nothing.
cat > "$work/bin/sudo" <<'FAKE'
#!/usr/bin/env bash
echo "$*" > "$RECORD"
FAKE
chmod +x "$work/bin/sudo"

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

# install_cached <extension directory> [file that the cache does not hold]
#
# Prints the exit status, and then the command that ran as root.
install_cached() {
  local status=0

  rm -rf "$work/cache" "$work/record"
  mkdir "$work/cache"
  echo 'built' > "$work/cache/openswoole.so"
  echo "$1" > "$work/cache/extension-dir"
  if [[ -n "${2:-}" ]]; then
    rm "$work/cache/$2"
  fi
  env PATH="$work/bin:$PATH" RECORD="$work/record" CACHE_PATH="$work/cache" "$SCRIPT" > /dev/null 2>&1 || status=$?
  echo "$status"
  if [[ -f "$work/record" ]]; then
    cat "$work/record"
  fi
}

expect 'the installation' "0
install -D -m 0644 $work/cache/openswoole.so /usr/lib/php/20240924/openswoole.so" \
  "$(install_cached '/usr/lib/php/20240924')"
expect 'no installation before the directories of PHP' '0' "$(install_cached '/tmp/usr/lib/php/20240924')"
expect 'no installation past the directories of PHP' '0' "$(install_cached '/usr/lib/php/20240924/../x')"
expect 'no installation without the extension' '0' "$(install_cached '/usr/lib/php/20240924' openswoole.so)"
expect 'no installation without the directory' '0' "$(install_cached '/usr/lib/php/20240924' extension-dir)"

if [[ "$failures" -gt 0 ]]; then
  echo "$failures cases failed."
  exit 1
fi
