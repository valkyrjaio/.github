#!/usr/bin/env bash
#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Tests of cherry-pick-commits.sh.
#
# Each case runs the script in a clone of a local repository. A `gh` stand-in
# answers the API calls, and its answers about the CI come from a list.
#
# Usage:
#
#     .github/ci/tests/cherry-pick-commits.sh
# ---------------------------------------------------------------------------

# A bare `run:` step invokes this script, so it sets `set -e`.
# `.github/workflows/README.md` holds the rule for each family, under Scripts.
set -e

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$SCRIPT_DIR/../scripts/cherry-pick-commits.sh"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
failures=0
case_name=""

export GIT_CONFIG_GLOBAL="$work/gitconfig" GIT_CONFIG_NOSYSTEM=1
git config --global user.name 'Bot'
git config --global user.email 'bot@example.com'
git config --global init.defaultBranch 26.x

mkdir "$work/bin"
cat > "$work/bin/gh" << 'STUB'
#!/usr/bin/env bash
set -e

printf '%s\n' "$*" >> "$WORK/gh.log"

filter='.'
previous=''
for argument in "$@"; do
  [[ "$previous" == '--jq' ]] && filter="$argument"
  previous="$argument"
done

# Takes the next answer from the list, and keeps the last one.
next_answer() {
  answer=$(head -n 1 "$WORK/ci")
  if [[ "$(wc -l < "$WORK/ci")" -gt 1 ]]; then
    tail -n +2 "$WORK/ci" > "$WORK/ci.rest"
    mv "$WORK/ci.rest" "$WORK/ci"
  fi
}

case "$*" in
  *'/workflows/ci.yml/runs?'*)
    sha=$(sed -E 's/.*head_sha=([0-9a-f]+).*/\1/' <<< "$*")
    # The run must belong to a commit that a test branch holds at this moment.
    git -C "$WORK/remote" for-each-ref --format='%(objectname) %(refname:short)' refs/heads/cherry-pick-test \
      | grep "^$sha " >> "$WORK/tested"
    next_answer

    # A `late:` answer arrives after the time of the run, so no case races the clock.
    if [[ "$answer" == late:* ]]; then
      answer="${answer#late:}"
      sleep "$((WAIT_SECONDS + 1))"
    fi

    if [[ "$answer" == 'backup' ]]; then
      git -C "$WORK/seed" push -q --force origin 26.x:master-backup
      answer='success'
    fi

    if [[ "$answer" == 'moved' ]]; then
      git -C "$WORK/seed" pull -q origin master
      echo "$RANDOM$RANDOM" >> "$WORK/seed/other"
      git -C "$WORK/seed" add other
      git -C "$WORK/seed" commit -q -m 'A concurrent merge'
      git -C "$WORK/seed" push -q origin master
      answer='success'
    fi

    case "$answer" in
      error) echo '{"message":"Server Error"}'; exit 1 ;;
      none) json='{"workflow_runs":[]}' ;;
      running) json='{"workflow_runs":[{"id":7,"status":"in_progress","conclusion":null,"html_url":"https://run/7"}]}' ;;
      *) json='{"workflow_runs":[{"id":7,"status":"completed","conclusion":"'"$answer"'","html_url":"https://run/7"}]}' ;;
    esac
    jq -r "$filter" <<< "$json"
    ;;
  *'/actions/runs/7/jobs'*)
    jq -r "$filter" <<< '{"jobs":[{"name":"Tools / PHPStan","conclusion":"success"},{"name":"Tools / PHPUnit","conclusion":"failure"},{"name":"Markdown","conclusion":"skipped"}]}'
    ;;
  'pr list'*) cat "$WORK/open-pull" ;;
  "api repos/o/r/pulls/5") cat "$WORK/pull.json" ;;
  *'--body-file comment.md') cat comment.md >> "$WORK/gh.log" ;;
  'pr create'*) echo 'https://pull/9' ;;
  *) ;;
esac
STUB
chmod +x "$work/bin/gh"

fail() {
  echo "FAIL $case_name: $1"
  sed 's/^/    /' "$work/log"
  failures=$((failures + 1))
}

# expect <what> <expected> <actual>
expect() {
  [[ "$2" == "$3" ]] || fail "$1 is '$3' rather than '$2'"
}

# expect_log <text>, where the calls to gh must hold the text
expect_log() {
  grep -qF -- "$1" "$work/gh.log" || fail "no call to gh holds '$1'"
}

remote() {
  git -C "$work/remote" "$@"
}

# begin <name> <ci.yml push branches> <CI answer>...
begin() {
  case_name="$1"
  local branches="$2"
  shift 2

  rm -rf "$work/remote" "$work/seed" "$work/clone"
  : > "$work/gh.log"
  : > "$work/tested"
  : > "$work/open-pull"
  printf '%s\n' "$@" > "$work/ci"

  git init -q --bare "$work/remote"
  git clone -q "$work/remote" "$work/seed" 2> /dev/null
  mkdir -p "$work/seed/.github/workflows"
  printf 'on:\n  push:\n    # Not read: cherry-pick-test/** in a comment.\n    branches: [ %s ]\n' "$branches" \
    > "$work/seed/.github/workflows/ci.yml"
  echo 'one' > "$work/seed/file"
  git -C "$work/seed" add -A
  git -C "$work/seed" commit -q -m 'Start'
  git -C "$work/seed" push -q origin HEAD:26.x HEAD:master
  echo 'two' > "$work/seed/file"
  git -C "$work/seed" commit -q -a --author 'Ann <ann@example.com>' -m '[Http] fix: Change the file (#5)'
  git -C "$work/seed" push -q origin 26.x
  hash=$(git -C "$work/seed" rev-parse HEAD)
  git -C "$work/seed" checkout -q -B master origin/master

  jq -n --arg hash "$hash" '{merged: true, base: {ref: "26.x"}, merge_commit_sha: $hash,
    title: "[Http] fix: Change the file", user: {login: "ann", id: 3, type: "User"},
    head: {ref: "fix/file"}, labels: [], body: ""}' > "$work/pull.json"
}

# clean_up <PR_NUMBER> <HASH> <DESTINATION>, as the last step of the workflow does
clean_up() {
  (
    cd "$work/clone"
    PR_NUMBER="$1" HASH="$2" DESTINATION="$3" bash "$SCRIPT" --delete-test-branches
  )
}

# run <WAIT_SECONDS> <PR_NUMBER> <HASH> <DESTINATION>, and sets `status`
run() {
  before=$(remote rev-parse master)
  git clone -q "$work/remote" "$work/clone"
  status=0
  : > "$work/log"
  (
    cd "$work/clone"
    WORK="$work" PATH="$work/bin:$PATH" GH_REPO='o/r' GITHUB_ACTOR='runner' \
      SUPPORTED_VERSIONS='' VALID_BRANCH_PATTERN='^2([6-9]).x$' POLL_SECONDS=0 \
      WAIT_SECONDS="$1" PR_NUMBER="$2" HASH="$3" DESTINATION="$4" bash "$SCRIPT"
  ) > "$work/log" 2>&1 || status=$?
  clean_up "$2" "$3" "$4" >> "$work/log" 2>&1 || fail 'the deletion of the test branches failed'
}

expect_no_test_branch() {
  expect 'the test branch' '' "$(remote for-each-ref refs/heads/cherry-pick-test)"
}

expect_landed() {
  expect 'the exit status' 0 "$status"
  expect 'the file on master' 'two' "$(remote show master:file)"
  expect 'the author' 'Ann' "$(remote log -1 --format=%an master)"
  expect 'the subject' '[Http] fix: Change the file (#5)' "$(remote log -1 --format=%s master)"
  expect_no_test_branch
}

# expect_pull_request <branch>
expect_pull_request() {
  expect 'the exit status' 0 "$status"
  expect 'master' "$before" "$(remote rev-parse master)"
  expect_no_test_branch
  expect 'the branch subject' '[Http] fix: Change the file.' "$(remote log -1 --format=%s "$1")"
  expect 'the branch author' 'Ann' "$(remote log -1 --format=%an "$1")"
  expect_log "pr create --head $1 --base master --title [Http] fix: Change the file --body"
  expect_log '--label cherry-pick-conflict'
}

WITH_TEST="'master', '*.x', 'cherry-pick-test/**'"
WITHOUT_TEST="'master', '*.x'"

# A run that starts late, and a failed read, are not a missing run.
begin 'a pass lands the tested commit' "$WITH_TEST" none error running success
run 60 5 '' ''
expect_landed
expect 'the tested commit' "$(remote rev-parse master) cherry-pick-test/5-to-master" "$(sort -u "$work/tested")"
expect 'the count of reads' 4 "$(wc -l < "$work/tested" | tr -d ' ')"
expect_log 'after its CI passed'

begin 'a moved destination is tested again' "$WITH_TEST" moved moved success
run 60 5 '' ''
expect_landed
expect 'the count of tested commits' 3 "$(sort -u "$work/tested" | wc -l | tr -d ' ')"
expect 'the last tested commit' "$(remote rev-parse master) cherry-pick-test/5-to-master" "$(tail -n 1 "$work/tested")"
expect 'the count of concurrent merges' 2 "$(remote log --format=%s master | grep -c 'A concurrent merge')"

begin 'a failure opens a pull request' "$WITH_TEST" failure
run 60 5 '' ''
expect_pull_request 'cherry-pick/5-to-master'
expect 'the file on the branch' 'two' "$(remote show cherry-pick/5-to-master:file)"
# shellcheck disable=SC2016 # The backticks are Markdown.
expect_log '- `Tools / PHPUnit`'
expect_log 'The CI of the copy failed, finish it in https://pull/9'
expect_log 'pr edit https://pull/9 --add-assignee ann'
grep -qF 'PHPStan' "$work/gh.log" && fail 'the comment names a job that passed'

begin 'a cancelled run opens a pull request' "$WITH_TEST" cancelled
run 60 5 '' ''
expect_pull_request 'cherry-pick/5-to-master'

begin 'a timeout opens a pull request' "$WITH_TEST" late:none
run 10 5 '' ''
expect_pull_request 'cherry-pick/5-to-master'
expect_log 'The time for the test of the copy ran out'
expect_log 'No CI run started for the copy'

begin 'a failed read is not a missing run' "$WITH_TEST" late:error
run 10 5 '' ''
expect_pull_request 'cherry-pick/5-to-master'
expect_log 'GitHub gave no answer'

begin 'a destination that keeps moving opens a pull request' "$WITH_TEST" late:moved
run 10 5 '' ''
expect 'the exit status' 0 "$status"
expect 'the file on master' 'one' "$(remote show master:file)"
expect_no_test_branch
expect_log 'moved each time the CI of a copy passed'
grep -qF 'No CI run started' "$work/gh.log" && fail 'the comment blames a missing run'

begin 'a repository without the line lands at once' "$WITHOUT_TEST" failure
run 60 5 '' ''
expect_landed
expect 'the tested commits' '' "$(cat "$work/tested")"
# shellcheck disable=SC2016 # The backticks are Markdown.
expect_log 'does not run on `cherry-pick-test/**`'

begin 'a CI with no job for a push lands' "$WITH_TEST" skipped
run 60 5 '' ''
expect_landed
expect_log 'its CI runs no job on a push'

begin 'a conflict opens a pull request and runs no test' "$WITH_TEST" success
echo 'three' > "$work/seed/file"
git -C "$work/seed" commit -q -a -m 'Conflict'
git -C "$work/seed" push -q origin master
run 60 5 '' ''
expect_pull_request 'cherry-pick/5-to-master'
expect 'the tested commits' '' "$(cat "$work/tested")"
expect_log 'The pick conflicted'
# shellcheck disable=SC2016 # The backticks are Markdown.
expect_log '- `file`'

begin 'a change that is there already does not land' "$WITH_TEST" success
echo 'two' > "$work/seed/file"
git -C "$work/seed" commit -q -a -m 'Same change'
git -C "$work/seed" push -q origin master
run 60 5 '' ''
expect 'the exit status' 0 "$status"
expect 'master' "$before" "$(remote rev-parse master)"
expect_log 'Holds the change already'

begin 'a refused push fails' "$WITH_TEST" success
# shellcheck disable=SC2016 # The hook expands its own argument.
printf '#!/bin/sh\n[ "$1" != refs/heads/master ]\n' > "$work/remote/hooks/update"
chmod +x "$work/remote/hooks/update"
run 60 5 '' ''
expect 'the exit status' 1 "$status"
expect 'master' "$before" "$(remote rev-parse master)"
expect_no_test_branch
expect_log 'The pick failed'

# add_branch <name> <file content>, which adds a version branch above 26.x
add_branch() {
  git -C "$work/seed" checkout -q -B "$1" origin/master
  if [[ "$2" != 'one' ]]; then
    echo "$2" > "$work/seed/file"
    git -C "$work/seed" commit -q -a -m "Content of $1"
  fi
  git -C "$work/seed" push -q origin "$1"
  git -C "$work/seed" checkout -q master
}

begin 'a failure on one branch does not stop the next' "$WITH_TEST" failure success
add_branch 27.x one
run 60 5 '' ''
expect_landed
expect 'the file on 27.x' 'one' "$(remote show 27.x:file)"
expect_log 'pr create --head cherry-pick/5-to-27.x --base 27.x'
# shellcheck disable=SC2016 # The backticks are Markdown.
expect_log '| `master` | Picked as'

begin 'a conflict on one branch does not stop the next' "$WITH_TEST" success
add_branch 27.x three
run 60 5 '' ''
expect_landed
expect 'the file on 27.x' 'three' "$(remote show 27.x:file)"
# shellcheck disable=SC2016 # The backticks are Markdown.
expect_log '| `27.x` | Conflict, resolve it in https://pull/9'

begin 'a branch that gets no time opens a pull request' "$WITH_TEST" late:success
add_branch 27.x one
run 10 5 '' ''
expect_pull_request 'cherry-pick/5-to-master'
expect 'the file on 27.x' 'two' "$(remote show 27.x:file)"
expect_log 'The picks before this one used the time'

begin 'a pick that lands names the pull request of an earlier run' "$WITH_TEST" success
echo 'https://pull/8' > "$work/open-pull"
run 60 5 '' ''
expect_landed
expect_log 'Close https://pull/8, because the change landed'

begin 'one refused push of the test branch is tried again' "$WITH_TEST" success
printf '#!/bin/sh\n[ -e refused ] && exit 0\ntouch refused\nexit 1\n' > "$work/remote/hooks/update"
chmod +x "$work/remote/hooks/update"
run 60 5 '' ''
expect_landed

begin 'the deletion leaves the branches of other runs' "$WITH_TEST" success
git -C "$work/seed" push -q origin HEAD:cherry-pick-test/5-to-master HEAD:cherry-pick-test/15-to-master \
  HEAD:cherry-pick-test/abc-to-27.x HEAD:cherry-pick-test/abc-to-master
git clone -q "$work/remote" "$work/clone"
clean_up 5 '' ''
clean_up '' abc master
expect 'the branches left' $'cherry-pick-test/15-to-master\ncherry-pick-test/abc-to-27.x' \
  "$(remote for-each-ref --format='%(refname:short)' refs/heads/cherry-pick-test)"
mv "$work/remote" "$work/gone"
clean_up 15 '' '' > "$work/log" 2>&1 || fail 'a deletion that cannot run fails the job'
grep -q '^::warning::' "$work/log" || fail 'a deletion that cannot run gives no warning'
rm -rf "$work/gone"

begin 'the backup of a manual run holds a concurrent merge' "$WITH_TEST" moved success
run 60 '' "$hash" master
expect_landed
expect 'the backup' "$(remote rev-parse master~1)" "$(remote rev-parse master-backup)"

begin 'another manual run can write the backup during the wait' "$WITH_TEST" backup
run 60 '' "$hash" master
expect_landed
expect 'the backup' "$before" "$(remote rev-parse master-backup)"

begin 'a manual run lands the tested commit' "$WITH_TEST" success
run 60 '' "$hash" master
expect_landed
expect 'the tested commit' "$(remote rev-parse master) cherry-pick-test/${hash:0:12}-to-master" "$(cat "$work/tested")"
expect 'the backup' "$before" "$(remote rev-parse master-backup)"

begin 'a manual run opens a pull request for a failure' "$WITH_TEST" failure
run 60 '' "$hash" master
expect_pull_request "cherry-pick/${hash:0:12}-to-master"
expect_log 'Co-authored-by: Ann <ann@example.com>'
expect_log 'pr edit https://pull/9 --add-assignee runner'

if [[ "$failures" -gt 0 ]]; then
  echo "$failures checks failed."
  exit 1
fi

echo 'Every case passed.'
