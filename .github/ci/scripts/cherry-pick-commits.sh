#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Commit cherry-pick.
#
# Picks one commit onto other branches, and pushes each pick straight to its
# branch. The script has two modes:
#
# - A manual run sets HASH and DESTINATION. The script picks HASH onto
#   DESTINATION, and a conflict fails the run.
# - A merged pull request sets PR_NUMBER. The script picks the merge commit onto
#   every supported version branch above the base branch, then onto master. A
#   conflict opens a pull request that holds the conflict markers. A comment on
#   the merged pull request then lists the result for each branch.
#
# Reads GH_TOKEN, GH_REPO, PR_NUMBER, HASH, DESTINATION, VALID_BRANCH_PATTERN,
# and SUPPORTED_VERSIONS from the environment. The working directory is a full
# clone of GH_REPO.
#
# Usage:
#
#     dot-github/.github/ci/scripts/cherry-pick-commits.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

SKIP_LABEL="no-cherry-pick"
# The pull request template carries this line as a checkbox.
SKIP_CHECKBOX="Keep this change on its base branch"
CONFLICT_LABEL="cherry-pick-conflict"
MARKER="cherry-pick-commits"
RUN_URL="${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-$GH_REPO}/actions/runs/${GITHUB_RUN_ID:-}"

# Each result is one Markdown table row. FAILED counts the destinations that hold neither the
# change nor a pull request for it.
RESULTS=()
FAILED=0

# Returns 0 for a pick, 1 for a conflict, 2 when the change is there already, 3 on a git failure.
# Git exits 1 for a conflict and for an empty pick, and 128 for a fatal error such as a missing
# committer identity. An empty pick leaves a clean status, and a conflict leaves unmerged paths.
pick_onto() {
  local destination="$1"
  local hash="$2"
  local status=0

  git fetch -q origin "$destination" || return 3
  git checkout -q -B "$destination" "origin/$destination" || return 3

  git cherry-pick -x "$hash" || status=$?

  if [[ "$status" -eq 0 ]]; then
    return 0
  fi

  if [[ "$status" -eq 1 ]] && [[ -z "$(git status --porcelain --untracked-files=no)" ]]; then
    git cherry-pick --skip || return 3
    return 2
  fi

  if [[ "$status" -eq 1 ]] && [[ -n "$(git diff --name-only --diff-filter=U)" ]]; then
    git cherry-pick --abort || return 3
    return 1
  fi

  git cherry-pick --abort > /dev/null 2>&1 || git reset -q --hard
  return 3
}

# Picks and pushes, and picks again when a concurrent merge moved the destination first.
# Sets PICK_STATUS to `picked`, `present`, `conflict`, or `failed`.
pick_and_push() {
  local destination="$1"
  local hash="$2"
  local attempt status

  for attempt in 1 2 3; do
    pick_onto "$destination" "$hash" && status=0 || status=$?

    case "$status" in
      0) ;;
      1) PICK_STATUS="conflict"; return 0 ;;
      2) PICK_STATUS="present"; return 0 ;;
      *) PICK_STATUS="failed"; return 0 ;;
    esac

    if git push -q origin "HEAD:refs/heads/$destination"; then
      PICK_STATUS="picked"
      return 0
    fi

    echo "The push to $destination was refused on attempt $attempt. Picking again."
    sleep "$attempt"
  done

  PICK_STATUS="failed"
}

# Opens the conflict pull request. It never pushes a branch that exists, since a person may fix it.
# Sets CONFLICT_URL, or returns 1. The caller runs it in a condition, so `set -e` is off here.
open_conflict_pull_request() {
  local destination="$1"
  local hash="$2"
  local title="$3"
  local author="$4"
  local author_id="$5"
  local branch="cherry-pick/$PR_NUMBER-to-$destination"
  local body notes conflicted="" reused=""

  CONFLICT_URL=""

  if git ls-remote --exit-code --heads origin "$branch" > /dev/null; then
    reused="yes"
  else
    git checkout -q -B "$branch" "origin/$destination" || return 1

    if ! git cherry-pick -x "$hash"; then
      # A delete that conflicts writes no marker, so the comment names every conflicted path.
      conflicted=$(git -c core.quotePath=false diff --name-only --diff-filter=U)

      # No unmerged path means no conflict. `-u` skips the nested `dot-github` checkout,
      # `--allow-empty` covers a conflicting delete, and the commit check wants a period.
      if [[ -z "$conflicted" ]] || ! git add -u \
        || ! git commit -q --no-verify --allow-empty -m "$title." -m "(cherry picked from commit $hash)"; then
        git cherry-pick --abort || git reset -q --hard
        return 1
      fi
    fi

    git push -q origin "HEAD:refs/heads/$branch" || return 1
  fi

  CONFLICT_URL=$(gh pr list --head "$branch" --base "$destination" --state open \
    --json url --jq '.[0].url // empty') || return 1

  if [[ -n "$CONFLICT_URL" ]]; then
    return 0
  fi

  gh label create "$CONFLICT_LABEL" --color B60205 \
    --description 'A cherry-pick that needs its conflicts resolved' > /dev/null 2>&1 || true

  # The squash merge takes this body as the commit body, so it holds only what stays true after
  # the merge: the ledger trailer and the author's credit. The instructions go in a comment.
  body="Cherry-pick of #$PR_NUMBER to \`$destination\`.

(cherry picked from commit $hash)

Co-authored-by: $author <$author_id+$author@users.noreply.github.com>"

  notes="The pick conflicted, so the commit holds the conflict markers. Resolve them on this branch, then merge."

  if [[ -n "$conflicted" ]]; then
    # shellcheck disable=SC2016 # The backticks are Markdown for the comment.
    notes+="

Check each conflicted path. A path the pick deletes holds the destination's copy and no marker.

$(sed 's/^/- `/; s/$/`/' <<< "$conflicted")"
  elif [[ -n "$reused" ]]; then
    notes+="

An earlier run made this branch, so this comment lists no conflicted paths. Compare the branch with #$PR_NUMBER, because a path the pick deletes holds no marker."
  fi

  CONFLICT_URL=$(gh pr create --head "$branch" --base "$destination" --title "$title" \
    --body "$body" --label "$CONFLICT_LABEL") || { CONFLICT_URL=""; return 1; }

  gh pr comment "$CONFLICT_URL" --body "$notes" > /dev/null \
    || echo "Could not comment on $CONFLICT_URL."

  # A bot or an outside contributor cannot take an assignment, and the pull request stands
  # without one.
  gh pr edit "$CONFLICT_URL" --add-assignee "$author" > /dev/null \
    || echo "Could not assign $author to $CONFLICT_URL."
}

# Records one destination's result, and logs it.
record() {
  local destination="$1"
  local result="$2"

  RESULTS+=("| \`$destination\` | $result |")
  echo "$destination: $result"
}

run_manual() {
  if [[ -z "$HASH" ]] || [[ -z "$DESTINATION" ]]; then
    echo "A manual run needs both a hash and a destination." >&2
    exit 1
  fi

  if [[ -n "$VALID_BRANCH_PATTERN" ]] && [[ "$DESTINATION" != "master" ]] \
    && ! [[ "$DESTINATION" =~ $VALID_BRANCH_PATTERN ]]; then
    echo "$DESTINATION does not match $VALID_BRANCH_PATTERN, and it is not master." >&2
    exit 1
  fi

  git push -q --force-with-lease origin "origin/$DESTINATION:refs/heads/$DESTINATION-backup"

  pick_and_push "$DESTINATION" "$HASH"

  case "$PICK_STATUS" in
    picked) echo "Picked $HASH onto $DESTINATION." ;;
    present) echo "$DESTINATION holds the change in $HASH already." ;;
    conflict) echo "$HASH conflicts with $DESTINATION. $DESTINATION does not change." >&2; exit 1 ;;
    *) echo "The pick onto $DESTINATION failed. $DESTINATION does not change." >&2; exit 1 ;;
  esac
}

run_merged_pull_request() {
  local pr_json merged base hash title author author_id author_type head_ref labels pr_body
  local base_major branch major destination
  local destinations=()

  pr_json=$(gh api "repos/$GH_REPO/pulls/$PR_NUMBER")
  merged=$(jq -r '.merged' <<< "$pr_json")
  base=$(jq -r '.base.ref' <<< "$pr_json")
  hash=$(jq -r '.merge_commit_sha' <<< "$pr_json")
  title=$(jq -r '.title' <<< "$pr_json")
  author=$(jq -r '.user.login' <<< "$pr_json")
  author_id=$(jq -r '.user.id' <<< "$pr_json")
  author_type=$(jq -r '.user.type' <<< "$pr_json")
  head_ref=$(jq -r '.head.ref' <<< "$pr_json")
  labels=$(jq -r '.labels[].name' <<< "$pr_json")
  pr_body=$(jq -r '.body // ""' <<< "$pr_json")

  if [[ "$merged" != "true" ]]; then
    echo "#$PR_NUMBER did not merge. Nothing to pick."
    return 0
  fi

  # A conflict pull request is the pick itself.
  case "$head_ref" in
    cherry-pick/*) echo "#$PR_NUMBER comes from $head_ref. Nothing to pick."; return 0 ;;
    *) ;;
  esac

  # Automation opens its own pull request on each version branch and on master.
  if [[ "$author_type" == "Bot" ]] || [[ "$head_ref" == deps/* ]]; then
    echo "#$PR_NUMBER is automation. Nothing to pick."
    return 0
  fi

  # The label must exist before an author can put it on the next pull request.
  gh label create "$SKIP_LABEL" --color C5DEF5 \
    --description 'Keep this change on its base branch only' > /dev/null 2>&1 || true

  if grep -qxF "$SKIP_LABEL" <<< "$labels"; then
    echo "#$PR_NUMBER carries $SKIP_LABEL. Nothing to pick."
    return 0
  fi

  # Anchored to the line start, so a blockquoted or indented copy of the line does not count.
  if grep -qiE "^[-*+] \[x\] $SKIP_CHECKBOX" <<< "$pr_body"; then
    echo "#$PR_NUMBER checks \"$SKIP_CHECKBOX\". Nothing to pick."
    return 0
  fi

  if ! [[ "$base" =~ ^[0-9]+\.x$ ]]; then
    echo "#$PR_NUMBER merged into $base, which is not a version branch. Nothing to pick."
    return 0
  fi

  base_major="${base%%.*}"

  while IFS= read -r branch; do
    major="${branch%%.*}"

    if [[ "$branch" =~ ^[0-9]+\.x$ ]] && [[ "$major" -gt "$base_major" ]] \
      && { [[ -z "$SUPPORTED_VERSIONS" ]] || [[ "$major" =~ $SUPPORTED_VERSIONS ]]; }; then
      destinations+=("$branch")
    fi
  done < <(git for-each-ref --format='%(refname:lstrip=3)' refs/remotes/origin/ | sort -n)

  if git show-ref -q --verify refs/remotes/origin/master; then
    destinations+=("master")
  fi

  if [[ "${#destinations[@]}" -eq 0 ]]; then
    echo "No branch sits above $base. Nothing to pick."
    return 0
  fi

  for destination in "${destinations[@]}"; do
    pick_and_push "$destination" "$hash"

    case "$PICK_STATUS" in
      picked)
        record "$destination" "Picked as $(git rev-parse --short HEAD)"
        ;;
      present)
        record "$destination" "Holds the change already"
        ;;
      conflict)
        if open_conflict_pull_request "$destination" "$hash" "$title" "$author" "$author_id"; then
          record "$destination" "Conflict, resolve it in $CONFLICT_URL"
        else
          record "$destination" "Conflict, and the pull request for it failed. See $RUN_URL"
          FAILED=$((FAILED + 1))
        fi
        ;;
      *)
        record "$destination" "The pick failed. See $RUN_URL"
        FAILED=$((FAILED + 1))
        ;;
    esac
  done

  BODY="### Cherry-pick to later branches

| Branch | Result |
| ------ | ------ |
$(printf '%s\n' "${RESULTS[@]}")"

  MARKER="$MARKER" BODY="$BODY" PR_NUMBER="$PR_NUMBER" "$SCRIPT_DIR/post-marked-comment.sh" \
    || echo "The result comment on #$PR_NUMBER failed."

  if [[ "$FAILED" -gt 0 ]]; then
    exit 1
  fi
}

if [[ -n "$PR_NUMBER" ]]; then
  run_merged_pull_request
else
  run_manual
fi
