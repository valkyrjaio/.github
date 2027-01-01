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
# Picks one commit onto other branches, and lands each pick when its CI passes.
# The script has two modes:
#
# - A manual run sets HASH and DESTINATION. The script picks HASH onto
#   DESTINATION, and a conflict fails the run.
# - A merged pull request sets PR_NUMBER. The script picks the merge commit onto
#   every supported version branch above the base branch, then onto master. A
#   conflict opens a pull request that holds the conflict markers. A comment on
#   the merged pull request then lists the result for each branch.
#
# Both modes push a clean pick to a `cherry-pick-test/` branch and wait for the
# CI of that commit. A pass pushes the same commit to the destination. A CI that
# fails, does not start, or does not finish in time opens a pull request. A pick
# lands with no test when its `ci.yml` names no `cherry-pick-test/**` branch, or
# when its CI runs no job on a push.
#
# Reads GH_TOKEN, GH_REPO, PR_NUMBER, HASH, DESTINATION, VALID_BRANCH_PATTERN,
# and SUPPORTED_VERSIONS from the environment. WAIT_SECONDS, START_SECONDS, and
# POLL_SECONDS are optional. The working directory is a full clone of GH_REPO.
#
# `--delete-test-branches` deletes the test branches of the run that has the same
# environment, and it picks nothing. The workflow calls it last in every end
# state, because a cancelled script cannot clean up after itself.
#
# Usage:
#
#     dot-github/.github/ci/scripts/cherry-pick-commits.sh [--delete-test-branches]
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

CI_WORKFLOW="ci.yml"
# A prefix of its own, so a push to a conflict pull request on `cherry-pick/` runs the CI once.
TEST_PREFIX="cherry-pick-test"
POLL_SECONDS="${POLL_SECONDS:-15}"
# Every destination shares the time. The app token lives for one hour.
DEADLINE=$((SECONDS + ${WAIT_SECONDS:-2700}))
# GitHub creates a run within seconds of a push, also when its jobs wait for a runner. So a run
# that is missing for longer is not expected, and the next destination needs the time.
START_SECONDS="${START_SECONDS:-300}"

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

# Returns 0 when a push of the checked-out commit to a test branch starts CI. GitHub reads the
# workflow from the pushed commit, so this reads the same file.
starts_ci() {
  # Only the `branches` key of `on.push` counts, so a pull request filter or a comment does not.
  git show "HEAD:.github/workflows/$CI_WORKFLOW" 2> /dev/null | awk -v branch="$TEST_PREFIX/**" '
    { sub(/(^|[[:space:]])#.*/, "") }
    /^[[:space:]]*$/ { next }
    { indent = match($0, /[^ ]/) }
    indent == 1 { in_on = /^on:/; in_push = 0 }
    in_push && indent <= push_indent { in_push = 0 }
    in_on && !in_push && /^ +push:/ { in_push = 1; push_indent = indent; in_branches = 0 }
    in_push && /^ +[a-z-]+:/ { in_branches = /^ +branches:/ }
    in_push && in_branches && index($0, branch) { found = 1 }
    END { exit !found }
  '
}

# Waits for the CI run that the push of one commit started.
# Sets CI_RESULT to `passed`, `skipped`, `failed`, `missing`, or `late`, and CI_NOTE to the reason.
wait_for_ci() {
  local commit="$1"
  local start_limit=$((SECONDS + START_SECONDS))
  local run id="" status conclusion url jobs

  CI_RESULT="late"
  CI_NOTE="GitHub gave no answer about the CI of the copy in the time that the job has."

  while true; do
    # A failed read counts as no answer yet, because the next pass asks again.
    run=$(gh api "repos/$GH_REPO/actions/workflows/$CI_WORKFLOW/runs?head_sha=$commit&event=push" \
      --jq '.workflow_runs[0] | "\(.id) \(.status) \(.conclusion) \(.html_url)"') || run=""

    if [[ "$run" == null* ]] && [[ -z "$id" ]]; then
      CI_NOTE="No CI run started for the copy in the time that the job has."

      if [[ "$SECONDS" -ge "$start_limit" ]]; then
        CI_RESULT="missing"
        CI_NOTE="GitHub started no CI run for the copy. A \`[skip ci]\` in the commit message has this effect."
        return 0
      fi
    elif [[ "$run" != null* ]] && [[ -n "$run" ]]; then
      read -r id status conclusion url <<< "$run"
      CI_NOTE="The CI of the copy did not finish in the time that the job has. See $url"

      if [[ "$status" == "completed" ]]; then
        case "$conclusion" in
          success) CI_RESULT="passed" ;;
          # Every job skips a push, so the repository has nothing to test here.
          skipped) CI_RESULT="skipped" ;;
          *)
            CI_RESULT="failed"
            # shellcheck disable=SC2016 # The backticks are Markdown for the comment.
            jobs=$(gh api --paginate "repos/$GH_REPO/actions/runs/$id/jobs?per_page=100" \
              --jq '.jobs[] | select(.conclusion != "success" and .conclusion != "skipped") | "- `\(.name)`"') \
              || jobs=""
            CI_NOTE="The CI of the copy ended with \`$conclusion\`. See $url${jobs:+

$jobs}"
            ;;
        esac

        return 0
      fi
    fi

    [[ "$SECONDS" -ge "$DEADLINE" ]] && return 0
    sleep "$POLL_SECONDS"
  done
}

# Pushes the checked-out commit to the destination, never with force, so the destination takes
# only the commit that was tested. Returns 1 when the destination moved, and 2 on another failure.
land() {
  local destination="$1"
  local base="$2"
  local attempt

  for attempt in 1 2 3; do
    if git push -q origin "HEAD:refs/heads/$destination"; then
      return 0
    fi

    if git fetch -q origin "$destination" \
      && [[ "$(git rev-parse "origin/$destination")" != "$base" ]]; then
      return 1
    fi

    echo "The push to $destination was refused on attempt $attempt."
    sleep "$attempt"
  done

  return 2
}

# Force-pushes the checked-out commit to its test branch. Only this script writes a test branch, so
# the force replaces nobody's work.
push_test_branch() {
  local test_branch="$1"
  local attempt

  for attempt in 1 2 3; do
    if git push -q --force origin "HEAD:refs/heads/$test_branch"; then
      return 0
    fi

    sleep "$attempt"
  done

  return 1
}

# Picks, tests, and lands, and starts again when the destination moved. Sets PICK_STATUS to
# `picked`, `present`, `conflict`, `untested`, or `failed`, and PICK_NOTE to the detail.
pick_and_land() {
  local destination="$1"
  local hash="$2"
  local branch="${PR_NUMBER:-${hash:0:12}}-to-$destination"
  local moved="" status base open_url

  PICK_STATUS="failed"
  PICK_NOTE=""

  while true; do
    pick_onto "$destination" "$hash" && status=0 || status=$?

    case "$status" in
      0) ;;
      1) PICK_STATUS="conflict"; break ;;
      2) PICK_STATUS="present"; break ;;
      *) break ;;
    esac

    base=$(git rev-parse "origin/$destination")

    # A first pick that runs no test needs no time. Every other pick stops at the deadline.
    if [[ "$SECONDS" -ge "$DEADLINE" ]] && { [[ -n "$moved" ]] || starts_ci; }; then
      PICK_STATUS="untested"
      CI_RESULT="late"
      PICK_NOTE="The picks before this one used the time that the job has."

      if [[ -n "$moved" ]]; then
        PICK_NOTE="\`$destination\` moved each time before a copy landed, and the time that the job has ran out."
      fi

      break
    fi

    if starts_ci; then
      push_test_branch "$TEST_PREFIX/$branch" || break
      wait_for_ci "$(git rev-parse HEAD)"

      case "$CI_RESULT" in
        passed) PICK_NOTE="after its CI passed" ;;
        skipped) PICK_NOTE="not tested, because its CI runs no job on a push" ;;
        *) PICK_STATUS="untested"; PICK_NOTE="$CI_NOTE"; break ;;
      esac
    else
      PICK_NOTE="not tested, because its \`$CI_WORKFLOW\` does not run on \`$TEST_PREFIX/**\`"
    fi

    # The backup is the tip that the pick lands on, so a restore drops the pick and nothing else.
    # A lease would refuse the push when another manual run wrote the backup during the wait.
    if [[ -z "$PR_NUMBER" ]]; then
      git push -q --force origin "$base:refs/heads/$destination-backup" || break
    fi

    land "$destination" "$base" && status=0 || status=$?

    if [[ "$status" -eq 0 ]]; then
      PICK_STATUS="picked"
      PICK_NOTE="$(git rev-parse --short HEAD), $PICK_NOTE"

      # An earlier run of the same pick can leave its pull request open.
      open_url=$(gh pr list --head "cherry-pick/$branch" --base "$destination" --state open \
        --json url --jq '.[0].url // empty') || open_url=""

      if [[ -n "$open_url" ]]; then
        PICK_NOTE+=". Close $open_url, because the change landed"
      fi

      break
    fi

    if [[ "$status" -eq 2 ]]; then
      break
    fi

    moved="yes"
    echo "$destination moved. Picking again."
  done
}

# A branch that stays is only litter, so a failure here is a warning and not a failed run.
delete_test_branches() {
  local key="$PR_NUMBER-to-*"
  local refs ref attempt

  # Another manual run can test the same hash for another destination.
  if [[ -z "$PR_NUMBER" ]]; then
    key="${HASH:0:12}-to-$DESTINATION"
  fi

  for attempt in 1 2 3; do
    if refs=$(git ls-remote origin "refs/heads/$TEST_PREFIX/$key"); then
      [[ -z "$refs" ]] && return 0

      while read -r _ ref; do
        git push -q origin --delete "$ref" || true
      done <<< "$refs"
    fi

    sleep "$attempt"
  done

  echo "::warning::Could not confirm that the branches $TEST_PREFIX/$key are gone."
}

# Opens the pull request for a pick that did not land. It never pushes a branch that exists, since
# a person may fix it. Reads SOURCE, TITLE, CO_AUTHOR, and ASSIGNEE. An empty reason means a
# conflict. Sets PULL_REQUEST_URL, or returns 1. The caller runs it in a condition, so `set -e` is
# off here.
open_pull_request() {
  local destination="$1"
  local hash="$2"
  local reason="$3"
  local branch="cherry-pick/${PR_NUMBER:-${hash:0:12}}-to-$destination"
  local body notes conflicted="" reused=""
  # The commit check wants a period on a branch commit, and the merged subject has none.
  local message=(-m "$TITLE." -m "(cherry picked from commit $hash)")

  PULL_REQUEST_URL=""

  if git ls-remote --exit-code --heads origin "$branch" > /dev/null; then
    reused="yes"
  else
    git checkout -q -B "$branch" "origin/$destination" || return 1

    if git cherry-pick -x "$hash"; then
      git commit -q --amend --no-verify "${message[@]}" || return 1
    else
      # A delete that conflicts writes no marker, so the comment names every conflicted path.
      conflicted=$(git -c core.quotePath=false diff --name-only --diff-filter=U)

      # No unmerged path means no conflict. `-u` skips the nested `dot-github` checkout, and
      # `--allow-empty` covers a conflicting delete.
      if [[ -z "$conflicted" ]] || ! git add -u \
        || ! git commit -q --no-verify --allow-empty "${message[@]}"; then
        git cherry-pick --abort || git reset -q --hard
        return 1
      fi
    fi

    git push -q origin "HEAD:refs/heads/$branch" || return 1
  fi

  PULL_REQUEST_URL=$(gh pr list --head "$branch" --base "$destination" --state open \
    --json url --jq '.[0].url // empty') || return 1

  if [[ -n "$PULL_REQUEST_URL" ]]; then
    return 0
  fi

  gh label create "$CONFLICT_LABEL" --color B60205 --force \
    --description 'A cherry-pick that a person must finish' > /dev/null 2>&1 || true

  # The squash merge takes this body as the commit body, so it holds only what stays true after
  # the merge: the ledger trailer and the author's credit. The instructions go in a comment.
  body="Cherry-pick of $SOURCE to \`$destination\`.

(cherry picked from commit $hash)

Co-authored-by: $CO_AUTHOR"

  if [[ -n "$reused" ]]; then
    notes="An earlier run made this branch, and this run did not change it. ${reason:-The pick conflicted, so the branch can hold conflict markers.}

Compare the branch with $SOURCE, because a path that a conflicted pick deletes holds no marker. Finish the pick on this branch, then merge."
  elif [[ -n "$conflicted" ]]; then
    # shellcheck disable=SC2016 # The backticks are Markdown for the comment.
    notes="The pick conflicted, so the commit holds the conflict markers. Resolve them on this branch, then merge.

Check each conflicted path. A path the pick deletes holds the destination's copy and no marker.

$(sed 's/^/- `/; s/$/`/' <<< "$conflicted")"
  else
    notes="The pick is clean, but it did not land. $reason

Get the checks to pass on this branch, then merge."
  fi

  PULL_REQUEST_URL=$(gh pr create --head "$branch" --base "$destination" --title "$TITLE" \
    --body "$body" --label "$CONFLICT_LABEL") || { PULL_REQUEST_URL=""; return 1; }

  gh pr comment "$PULL_REQUEST_URL" --body "$notes" > /dev/null \
    || echo "Could not comment on $PULL_REQUEST_URL."

  # A bot or an outside contributor cannot take an assignment, and the pull request stands
  # without one.
  gh pr edit "$PULL_REQUEST_URL" --add-assignee "$ASSIGNEE" > /dev/null \
    || echo "Could not assign $ASSIGNEE to $PULL_REQUEST_URL."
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

  pick_and_land "$DESTINATION" "$HASH"

  case "$PICK_STATUS" in
    picked) echo "Picked $HASH onto $DESTINATION as $PICK_NOTE." ;;
    present) echo "$DESTINATION holds the change in $HASH already." ;;
    conflict) echo "$HASH conflicts with $DESTINATION. $DESTINATION does not change." >&2; exit 1 ;;
    untested)
      echo "$PICK_NOTE"
      SOURCE="$HASH"
      # A merged subject ends in the number of its pull request.
      TITLE=$(git log -1 --format=%s "$HASH" | sed -E 's/ \(#[0-9]+\)$//; s/\.$//')
      CO_AUTHOR=$(git log -1 --format='%an <%ae>' "$HASH")
      ASSIGNEE="$GITHUB_ACTOR"

      if ! open_pull_request "$DESTINATION" "$HASH" "$PICK_NOTE"; then
        echo "The pull request for it failed. $DESTINATION does not change." >&2
        exit 1
      fi

      echo "$DESTINATION does not change. Finish the pick in $PULL_REQUEST_URL."
      ;;
    *) echo "The pick onto $DESTINATION failed. $DESTINATION does not change." >&2; exit 1 ;;
  esac
}

run_merged_pull_request() {
  local pr_json merged base hash author author_id author_type head_ref labels pr_body
  local base_major branch major destination result
  local destinations=()

  pr_json=$(gh api "repos/$GH_REPO/pulls/$PR_NUMBER")
  merged=$(jq -r '.merged' <<< "$pr_json")
  base=$(jq -r '.base.ref' <<< "$pr_json")
  hash=$(jq -r '.merge_commit_sha' <<< "$pr_json")
  TITLE=$(jq -r '.title' <<< "$pr_json")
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

  SOURCE="#$PR_NUMBER"
  CO_AUTHOR="$author <$author_id+$author@users.noreply.github.com>"
  ASSIGNEE="$author"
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
    pick_and_land "$destination" "$hash"

    case "$PICK_STATUS" in
      picked)
        record "$destination" "Picked as $PICK_NOTE"
        ;;
      present)
        record "$destination" "Holds the change already"
        ;;
      conflict)
        if open_pull_request "$destination" "$hash" ""; then
          record "$destination" "Conflict, resolve it in $PULL_REQUEST_URL"
        else
          record "$destination" "Conflict, and the pull request for it failed. See $RUN_URL"
          FAILED=$((FAILED + 1))
        fi
        ;;
      untested)
        case "$CI_RESULT" in
          failed) result="The CI of the copy failed" ;;
          missing) result="No CI started for the copy" ;;
          *) result="The time for the copy ran out" ;;
        esac

        if open_pull_request "$destination" "$hash" "$PICK_NOTE"; then
          record "$destination" "$result, finish it in $PULL_REQUEST_URL"
        else
          record "$destination" "$result, and the pull request for it failed. See $RUN_URL"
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

# The branch names and the ledger line need the full hash, and a person can enter a short one.
if [[ -z "$PR_NUMBER" ]] && [[ -n "$HASH" ]]; then
  HASH=$(git rev-parse --verify "$HASH^{commit}")
fi

if [[ "$1" == "--delete-test-branches" ]]; then
  delete_test_branches || echo "::warning::The deletion of the test branches failed."
elif [[ -n "$PR_NUMBER" ]]; then
  run_merged_pull_request
else
  run_manual
fi
