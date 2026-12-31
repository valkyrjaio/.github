#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Test vector checkout for a review.
#
# Gives a Claude review the test vectors in RUNNER_TEMP/test-vectors. The
# bot and `scripts/local-review.sh` both run this script, so both read the
# same vectors. The source depends on the repository under review:
#
#   - A repository that holds vectors is reviewed against its own files, so the
#     script clones nothing. `forseti` is one on every branch.
#   - A repository with a `parity.json` gets the commit it pins, because its
#     tests run against that commit.
#   - Any other repository gets the branch of `forseti` that the pull request
#     bases on. A stacked pull request bases on a branch that `forseti` does
#     not hold, so it gets the default branch of the repository under review,
#     and then `master`, whichever holds vectors first.
#
# The directory always exists, and it is empty when the script clones nothing
# or a checkout fails. A failed checkout is a warning and not an error: the
# test suite reports a pin that no repository holds, and a review without the
# vectors is still a review.
#
# Reads REPOSITORY, BASE_REF, DEFAULT_REF, and RUNNER_TEMP from the
# environment, and the repository under review from the current directory.
#
# Usage:
#
#     .github/ci/scripts/checkout-review-vectors.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

FORSETI_REPOSITORY='https://github.com/valkyrjaio/forseti.git'
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DESTINATION="$RUNNER_TEMP/test-vectors"

# GitHub answers a missing repository with a request for credentials, and a prompt would hang the run.
export GIT_TERMINAL_PROMPT=0

# Leaves the directory empty, so the reviewer never reads half of a checkout.
continue_without_vectors() {
  rm -rf -- "$DESTINATION"
  mkdir -p -- "$DESTINATION"
  echo "$1"
  exit 0
}

if [[ "${REPOSITORY##*/}" == 'forseti' ]] || compgen -G 'component/*/vectors' > /dev/null; then
  continue_without_vectors 'The repository under review holds the test vectors.'
fi

if [[ -f parity.json ]]; then
  # The path that the script exports is for a test suite, and a review runs none.
  GITHUB_ENV=/dev/null "$SCRIPT_DIR/checkout-test-vectors.sh" \
    || continue_without_vectors '::warning::The review reads no test vectors, because the checkout of the pinned commit failed.'
  exit 0
fi

# Clones a branch of forseti when it holds vectors. The result is 1 for a branch that forseti does
# not hold, and 2 for a branch without vectors. A query or a clone that fails ends the script.
clone_branch() {
  local branch="$1"
  local status=0

  [[ -n "$branch" ]] || return 1

  git ls-remote --exit-code --heads "$FORSETI_REPOSITORY" "refs/heads/$branch" > /dev/null || status=$?

  case "$status" in
    0) ;;
    2) return 1 ;;
    *) continue_without_vectors '::warning::The review reads no test vectors, because the forseti repository did not answer.' ;;
  esac

  rm -rf -- "$DESTINATION"
  git clone --quiet --depth 1 --branch "$branch" "$FORSETI_REPOSITORY" "$DESTINATION" \
    || continue_without_vectors "::warning::The review reads no test vectors, because the clone of $branch failed."

  [[ -d "$DESTINATION/component" ]] || return 2

  echo "The review reads the test vectors from the $branch branch of forseti."
}

status=0
clone_branch "$BASE_REF" || status=$?

# A base branch that forseti holds is the line the change lands on, so its answer is final. The
# vectors of another line can state other behavior.
case "$status" in
  0) exit 0 ;;
  2) continue_without_vectors "The $BASE_REF branch of forseti holds no test vectors." ;;
  *) ;;
esac

# A stacked pull request bases on a feature branch, and nothing here says where its stack lands.
for candidate in "$DEFAULT_REF" master; do
  if clone_branch "$candidate"; then
    exit 0
  fi
done

continue_without_vectors "::warning::The review reads no test vectors, because forseti holds none for $BASE_REF."
