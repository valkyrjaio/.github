#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Tests of resolve-php-extension-cache.sh.
#
# Usage:
#
#     .github/ci/tests/resolve-php-extension-cache.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$SCRIPT_DIR/../scripts/resolve-php-extension-cache.sh"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
failures=0

mkdir "$work/bin"

# A double of curl: it gives the answer of PECL, or it fails. It fails for any other request.
cat > "$work/bin/curl" <<'FAKE'
#!/usr/bin/env bash
[[ "$1" == '--fail' ]] || exit 2
[[ "${!#}" == 'https://pecl.php.net/rest/r/openswoole/stable.txt' ]] || exit 2
[[ -n "$FAKE_PECL" ]] || exit 22
printf '%s' "$FAKE_PECL"
FAKE
chmod +x "$work/bin/curl"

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

# resolve <extensions> <answer of PECL> <image name> <image version>
#
# Prints the exit status, and then the outputs.
resolve() {
  local status=0

  : > "$work/output"
  env PATH="$work/bin:$PATH" GITHUB_OUTPUT="$work/output" RUNNER_TEMP="$work" PHP_VERSION=8.4 \
    EXTENSIONS="$1" FAKE_PECL="$2" ImageOS="$3" ImageVersion="$4" \
    "$SCRIPT" > /dev/null 2>&1 || status=$?
  echo "$status"
  cat "$work/output"
}

resolved="0
key=php-openswoole-26.11.1-php-8.4-ubuntu26-1.2-$(uname -m)
path=$work/php-openswoole
version=26.11.1"

expect 'a key for OpenSwoole alone' "$resolved" "$(resolve 'openswoole' '26.11.1' ubuntu26 1.2)"
expect 'a key for OpenSwoole in a list' "$resolved" "$(resolve 'mbstring, openswoole, xdebug' '26.11.1' ubuntu26 1.2)"
expect 'no key without OpenSwoole' '0' "$(resolve 'mbstring, intl' '26.11.1' ubuntu26 1.2)"
expect 'no key for a version that the caller pins' '0' "$(resolve 'openswoole-26.2.0' '26.11.1' ubuntu26 1.2)"
expect 'no key when PECL does not answer' '0' "$(resolve 'openswoole' '' ubuntu26 1.2)"
expect 'no key for text before the version' '0' "$(resolve 'openswoole' 'v26.11.1' ubuntu26 1.2)"
expect 'no key for text after the version' '0' "$(resolve 'openswoole' '26.11.1RC1' ubuntu26 1.2)"
expect 'no key without the name of the image' '0' "$(resolve 'openswoole' '26.11.1' '' 1.2)"
expect 'no key without the version of the image' '0' "$(resolve 'openswoole' '26.11.1' ubuntu26 '')"

if [[ "$failures" -gt 0 ]]; then
  echo "$failures cases failed."
  exit 1
fi
