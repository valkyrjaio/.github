#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Mutation testing issue.
#
# Keeps one open issue in GH_REPO that shows the latest mutation testing
# results. Each run edits that issue, which notifies nobody. The run adds a
# comment only when a component got worse or stopped finishing.
#
# `mutation_testing_report.py` writes the text. It reads the results of the
# run before from a hidden line in the issue, so no other storage is needed.
#
# Reads GH_TOKEN, GH_REPO, APP_SLUG, COMPONENTS, REF, SHA, RUN_URL and DRY_RUN
# from the environment, and the reports from the `reports` directory.
#
# Usage:
#
#     .github/ci/scripts/report-mutation-testing.sh
# ---------------------------------------------------------------------------

# A bare `run:` block invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

LABEL='mutation-testing'
TITLE='Weekly mutation testing'

mkdir -p reports

# The author filter keeps an issue that a person labeled from being overwritten.
number="$(gh issue list --app "$APP_SLUG" --label "$LABEL" --state open --limit 1 \
  --json number --jq '.[0].number // empty')"

: > previous.md

if [[ -n "$number" ]]; then
  gh issue view "$number" --json body --jq .body > previous.md
fi

python3 "$SCRIPT_DIR/mutation_testing_report.py" reports previous.md body.md comment.md

cat body.md >> "${GITHUB_STEP_SUMMARY:-/dev/null}"

if [[ "$DRY_RUN" == 'true' ]]; then
  cat body.md comment.md
  exit 0
fi

if [[ -z "$number" ]]; then
  gh label create "$LABEL" --color C5DEF5 --force \
    --description 'Wrong changes that no test notices'
  gh issue create --title "$TITLE" --label "$LABEL" --body-file body.md
  exit 0
fi

gh issue edit "$number" --body-file body.md

if [[ -s comment.md ]]; then
  gh issue comment "$number" --body-file comment.md
fi
