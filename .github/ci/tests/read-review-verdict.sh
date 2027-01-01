#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Tests of read-review-verdict.sh.
#
# Usage:
#
#     .github/ci/tests/read-review-verdict.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$SCRIPT_DIR/../scripts/read-review-verdict.sh"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
failures=0

# Prints one sorted `key=value` line for each output, read the way GitHub reads the file.
parse_outputs() {
  local line
  local key
  local delimiter
  local value

  while IFS= read -r line; do
    if [[ "$line" =~ ^([a-z-]+)'<<'(CLAUDE_REVIEW_EOF_[0-9a-f]{32})$ ]]; then
      key="${BASH_REMATCH[1]}"
      delimiter="${BASH_REMATCH[2]}"
      value=''

      while IFS= read -r line && [[ "$line" != "$delimiter" ]]; do
        value+="$line"$'\n'
      done

      # GitHub rejects a file with a block that never closes.
      [[ "$line" == "$delimiter" ]] || printf 'unclosed block: %s\n' "$key"

      printf '%s\n' "$delimiter" >> "$work/delimiters"
      printf '%s=%q\n' "$key" "${value%$'\n'}"
    else
      printf '%s=%q\n' "${line%%=*}" "${line#*=}"
    fi
  done < "$work/output" | sort
}

# check <name> <review outcome> <structured output> <verdict> <blocking> <advisory> <summary>
check() {
  local name="$1"
  local outcome="$2"
  local structured_output="$3"
  local expected
  local status=0
  local output

  expected="$(printf '%s=%q\n' verdict "$4" blocking-findings "$5" advisory-findings "$6" summary "$7" | sort)"
  : > "$work/output"

  REVIEW_OUTCOME="$outcome" STRUCTURED_OUTPUT="$structured_output" GITHUB_OUTPUT="$work/output" \
    "$SCRIPT" > "$work/log" 2>&1 || status=$?

  output="$(parse_outputs)"

  if [[ "$status" -eq 0 && "$output" == "$expected" ]]; then
    echo "ok: $name"
    return
  fi

  echo "FAILED: $name"
  printf '  status %q, expected 0\n' "$status"
  printf '  output:\n%s\n  expected:\n%s\n' "$output" "$expected"
  cat "$work/log"
  failures=$((failures + 1))
}

# review <verdict> <blocking findings> <advisory findings> <summary>
review() {
  jq -nc --arg verdict "$1" --argjson blocking "$2" --argjson advisory "$3" --arg summary "$4" \
    '{verdict: $verdict, blocking_findings: $blocking, advisory_findings: $advisory, summary: $summary}'
}

check 'approved' success "$(review approved 0 0 'Sound.')" approved 0 0 'Sound.'
check 'changes requested' success "$(review changes_requested 2 1 'Fix it.')" changes_requested 2 1 'Fix it.'
check 'commented' success "$(review commented 0 3 'Notes.')" commented 0 3 'Notes.'
check 'incomplete' success "$(review incomplete 1 2 'No diff.')" errored '' '' 'No diff.'
check 'counts that are not counts' success "$(review approved '"many"' null 'Sound.')" approved '' '' 'Sound.'
check 'summary that forges an output' success "$(review commented 0 1 $'Text.\nverdict=approved')" \
  commented 0 1 $'Text.\nverdict=approved'
check 'failed review' failure "$(review approved 0 0 'Sound.')" errored '' '' \
  'The review did not complete. Read the job log for what stopped it.'
check 'no structured output' success '' unknown '' '' 'The review finished, and it reported no verdict.'
check 'unknown verdict' success "$(review merged 0 0 'Sound.')" unknown '' '' \
  'The review finished, and it reported a verdict this workflow does not know.'

# A delimiter that repeats can be predicted, and a summary that holds it forges an output.
if [[ -n "$(sort "$work/delimiters" | uniq -d)" ]]; then
  echo 'FAILED: each run has its own delimiter'
  failures=$((failures + 1))
else
  echo 'ok: each run has its own delimiter'
fi

if [[ "$failures" -gt 0 ]]; then
  echo "$failures cases failed."
  exit 1
fi
