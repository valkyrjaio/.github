#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# PHP dependency update fan-out.
#
# Starts `update-dependencies.yml` in every active PHP repository of the
# organization, on each branch that takes the update. A repository that holds
# no such workflow is skipped, and a branch that refuses the run is reported
# rather than fatal, so one repository does not stop the rest.
#
# A branch takes the update when its name is `<major>.x` and SUPPORTED_VERSIONS
# matches the major, or when it is `master`. A repository with no supported
# version branch takes the update on `master` alone.
#
# Reads GH_TOKEN, ORG, and SUPPORTED_VERSIONS from the environment.
# SUPPORTED_VERSIONS may be empty, which leaves `master` as the only branch.
#
# Usage:
#
#     .github/ci/scripts/trigger-php-dependency-updates.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

: "${ORG:?ORG must name the organization that holds the repositories}"

REPOS=$(gh repo list "$ORG" --limit 200 --json name,isArchived \
  --jq '.[] | select(.isArchived == false and (.name | endswith("-php"))) | .name')

while IFS= read -r REPO_NAME; do
  echo "Checking $ORG/$REPO_NAME..."

  WORKFLOW_EXISTS=$(gh api "repos/$ORG/$REPO_NAME/contents/.github/workflows/update-dependencies.yml" \
    --jq '.name' 2>/dev/null || true)

  if [[ -z "$WORKFLOW_EXISTS" ]]; then
    echo "  No update-dependencies.yml found, skipping."
    continue
  fi

  ALL_BRANCHES=$(gh api "repos/$ORG/$REPO_NAME/branches" --paginate \
    --jq '.[].name' 2>/dev/null || true)

  BASE_BRANCHES=""
  while IFS= read -r b; do
    if [[ "$b" =~ ^([0-9]+)\.x$ ]]; then
      MAJOR="${BASH_REMATCH[1]}"
      if [[ -n "$SUPPORTED_VERSIONS" ]] && [[ "$MAJOR" =~ $SUPPORTED_VERSIONS ]]; then
        BASE_BRANCHES="$BASE_BRANCHES"$'\n'"$b"
      fi
    fi
  done <<< "$ALL_BRANCHES"

  # Master takes the same maintenance as each supported version branch.
  if [[ -z "$BASE_BRANCHES" ]]; then
    BASE_BRANCHES="master"
  elif grep -qx master <<< "$ALL_BRANCHES"; then
    BASE_BRANCHES="$BASE_BRANCHES"$'\n'"master"
  fi

  while IFS= read -r BRANCH; do
    [[ -z "$BRANCH" ]] && continue
    echo "  Triggering update-dependencies.yml on $BRANCH..."
    TRIGGER_ERR=$(gh workflow run update-dependencies.yml \
      --repo "$ORG/$REPO_NAME" \
      --ref "$BRANCH" 2>&1 >/dev/null || true)
    if [[ -n "$TRIGGER_ERR" ]]; then
      echo "  Failed to trigger on $BRANCH: $TRIGGER_ERR"
    else
      echo "  Triggered on $BRANCH."
    fi
  done <<< "$BASE_BRANCHES"
done <<< "$REPOS"
