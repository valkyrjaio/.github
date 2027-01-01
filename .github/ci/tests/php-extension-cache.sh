#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Tests of resolve-php-extension-cache.sh, collect-built-php-extension.sh, and
# install-cached-php-extension.sh.
#
# Usage:
#
#     .github/ci/tests/php-extension-cache.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SCRIPTS="$SCRIPT_DIR/../scripts"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
failures=0

mkdir "$work/bin"

# A double of curl: it gives the answer of PECL, or it fails.
cat > "$work/bin/curl" <<'FAKE'
#!/usr/bin/env bash
[[ -n "$FAKE_PECL" ]] || exit 22
printf '%s' "$FAKE_PECL"
FAKE

# A double of PHP: it reports the loaded version and the extension directory.
cat > "$work/bin/php" <<'FAKE'
#!/usr/bin/env bash
case "$2" in
  *phpversion*) printf '%s' "$FAKE_LOADED" ;;
  *) printf '%s' "$FAKE_DIRECTORY" ;;
esac
FAKE

# A double of sudo: it prints the command and runs nothing.
cat > "$work/bin/sudo" <<'FAKE'
#!/usr/bin/env bash
echo "sudo $*"
FAKE
chmod +x "$work"/bin/*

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

# resolve <extensions> <answer of PECL> <image version>
resolve() {
  : > "$work/output"
  env PATH="$work/bin:$PATH" GITHUB_OUTPUT="$work/output" RUNNER_TEMP="$work" PHP_VERSION=8.4 \
    EXTENSIONS="$1" FAKE_PECL="$2" ImageOS=ubuntu26 ImageVersion="$3" \
    "$SCRIPTS/resolve-php-extension-cache.sh" > /dev/null
  cat "$work/output"
}

resolved="key=php-openswoole-26.11.1-php-8.4-ubuntu26-1.2-$(uname -m)
path=$work/php-openswoole
version=26.11.1"

expect 'a key for OpenSwoole alone' "$resolved" "$(resolve 'openswoole' '26.11.1' '1.2')"
expect 'a key for OpenSwoole in a list' "$resolved" "$(resolve 'mbstring, openswoole, xdebug' '26.11.1' '1.2')"
expect 'no key without OpenSwoole' '' "$(resolve 'mbstring, intl' '26.11.1' '1.2')"
expect 'no key for a version that the caller pins' '' "$(resolve 'openswoole-26.2.0' '26.11.1' '1.2')"
expect 'no key when PECL does not answer' '' "$(resolve 'openswoole' '' '1.2')"
expect 'no key when PECL names no version' '' "$(resolve 'openswoole' '<html>' '1.2')"
expect 'no key when the runner names no image' '' "$(resolve 'openswoole' '26.11.1' '')"

mkdir "$work/extensions"
echo 'built' > "$work/extensions/openswoole.so"

# collect <loaded version> <extension directory>
collect() {
  : > "$work/output"
  rm -rf "$work/cache"
  env PATH="$work/bin:$PATH" GITHUB_OUTPUT="$work/output" CACHE_PATH="$work/cache" VERSION=26.11.1 \
    FAKE_LOADED="$1" FAKE_DIRECTORY="$2" \
    "$SCRIPTS/collect-built-php-extension.sh" > /dev/null
  cat "$work/output"
}

expect 'the collection of the built version' 'collected=true' "$(collect '26.11.1' "$work/extensions")"
expect 'the collected extension' 'built' "$(<"$work/cache/openswoole.so")"
expect 'the collected directory' "$work/extensions" "$(<"$work/cache/extension-dir")"
expect 'no collection of another version' '' "$(collect '26.11.0' "$work/extensions")"
expect 'no collection when PHP loads none' '' "$(collect '' "$work/extensions")"
expect 'no collection without the file' '' "$(collect '26.11.1' "$work/missing")"

# install_cached <extension directory>
install_cached() {
  rm -rf "$work/cache"
  mkdir "$work/cache"
  echo 'built' > "$work/cache/openswoole.so"
  if [[ -n "$1" ]]; then
    echo "$1" > "$work/cache/extension-dir"
  fi
  env PATH="$work/bin:$PATH" CACHE_PATH="$work/cache" "$SCRIPTS/install-cached-php-extension.sh" | head -n 1
}

expect 'the installation' \
  "sudo install -D -m 0644 $work/cache/openswoole.so /usr/lib/php/20240924/openswoole.so" \
  "$(install_cached '/usr/lib/php/20240924')"
expect 'no installation outside the directories of PHP' \
  "'/etc' is no extension directory of PHP, so PHP builds the extension." \
  "$(install_cached '/etc')"
expect 'no installation from an incomplete cache' \
  'The cache holds no complete extension, so PHP builds it.' \
  "$(install_cached '')"

if [[ "$failures" -gt 0 ]]; then
  echo "$failures cases failed."
  exit 1
fi
