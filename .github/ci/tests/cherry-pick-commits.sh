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
  'pr create'*)
    [[ -e "$WORK/no-pull" ]] && exit 1
    echo 'https://pull/9'
    ;;
  *) ;;
esac
STUB
chmod +x "$work/bin/gh"

fail() {
  local message="$1"

  echo "FAIL $case_name: $message"
  sed 's/^/    /' "$work/log"
  failures=$((failures + 1))
}

# expect <what> <expected> <actual>
expect() {
  local what="$1"
  local expected="$2"
  local actual="$3"

  [[ "$expected" == "$actual" ]] || fail "$what is '$actual' rather than '$expected'"
}

# expect_log <text>, where the calls to gh must hold the text
expect_log() {
  local text="$1"

  grep -qF -- "$text" "$work/gh.log" || fail "no call to gh holds '$text'"
}

remote() {
  git -C "$work/remote" "$@"
}

# begin <name> <ci.yml push branches> <CI answer>...
begin() {
  case_name="$1"
  local branches="$2"
  shift 2

  rm -rf "$work/remote" "$work/seed" "$work/clone" "$work/no-pull"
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
  local number="$1"
  local commit="$2"
  local destination="$3"

  (
    cd "$work/clone"
    PR_NUMBER="$number" HASH="$commit" DESTINATION="$destination" bash "$SCRIPT" --delete-test-branches
  )
}

# run <WAIT_SECONDS> <PR_NUMBER> <HASH> <DESTINATION>, and sets `status`
run() {
  local wait_seconds="$1"
  local number="$2"
  local commit="$3"
  local destination="$4"

  before=$(remote rev-parse master)
  git clone -q "$work/remote" "$work/clone"
  status=0
  : > "$work/log"
  (
    cd "$work/clone"
    WORK="$work" PATH="$work/bin:$PATH" GH_REPO='o/r' GITHUB_ACTOR='runner' \
      SUPPORTED_VERSIONS='' VALID_BRANCH_PATTERN='^2([6-9]).x$' POLL_SECONDS=0 \
      WAIT_SECONDS="$wait_seconds" PR_NUMBER="$number" HASH="$commit" DESTINATION="$destination" bash "$SCRIPT"
  ) > "$work/log" 2>&1 || status=$?
  clean_up "$number" "$commit" "$destination" >> "$work/log" 2>&1 || fail 'the deletion of the test branches failed'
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
  local branch="$1"

  expect 'the exit status' 0 "$status"
  expect 'master' "$before" "$(remote rev-parse master)"
  expect_no_test_branch
  expect 'the branch subject' '[Http] fix: Change the file.' "$(remote log -1 --format=%s "$branch")"
  expect 'the branch author' 'Ann' "$(remote log -1 --format=%an "$branch")"
  expect_log "pr create --head $branch --base master --title [Http] fix: Change the file --body"
  expect_log '--label cherry-pick-conflict'
}

# hook <shell command>, which a push runs for each branch with the name of the branch in `$1`
hook() {
  local command="$1"

  printf '#!/bin/sh\n%s\n' "$command" > "$work/remote/hooks/update"
  chmod +x "$work/remote/hooks/update"
}

# refuse <branch pattern>, and refuse_once <branch pattern>
refuse() {
  local pattern="$1"

  hook "case \"\$1\" in $pattern) exit 1 ;; esac"
}

refuse_once() {
  local pattern="$1"

  hook "case \"\$1\" in $pattern) [ -e refused ] || { touch refused; exit 1; } ;; esac"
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
refuse 'refs/heads/master'
run 60 5 '' ''
expect 'the exit status' 1 "$status"
expect 'master' "$before" "$(remote rev-parse master)"
expect_no_test_branch
expect_log 'The pick failed'

# add_branch <name> <file content>, which adds a version branch above 26.x
add_branch() {
  local name="$1"
  local content="$2"

  git -C "$work/seed" checkout -q -B "$name" origin/master
  if [[ "$content" != 'one' ]]; then
    echo "$content" > "$work/seed/file"
    git -C "$work/seed" commit -q -a -m "Content of $name"
  fi
  git -C "$work/seed" push -q origin "$name"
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
refuse_once 'refs/heads/cherry-pick-test/*'
run 60 5 '' ''
expect_landed

begin 'one refused push of the destination is tried again' "$WITH_TEST" success
refuse_once 'refs/heads/master'
run 60 5 '' ''
expect_landed
expect 'the count of tested commits' 1 "$(sort -u "$work/tested" | wc -l | tr -d ' ')"

begin 'a test branch that no push reaches fails' "$WITH_TEST" success
refuse 'refs/heads/cherry-pick-test/*'
run 60 5 '' ''
expect 'the exit status' 1 "$status"
expect 'master' "$before" "$(remote rev-parse master)"
expect 'the tested commits' '' "$(cat "$work/tested")"
expect_log 'The pick failed'

begin 'a backup that no push reaches fails' "$WITH_TEST" success
refuse 'refs/heads/master-backup'
run 60 '' "$hash" master
expect 'the exit status' 1 "$status"
expect 'master' "$before" "$(remote rev-parse master)"
expect_no_test_branch

begin 'a failure without a pull request fails' "$WITH_TEST" failure
: > "$work/no-pull"
run 60 5 '' ''
expect 'the exit status' 1 "$status"
expect 'master' "$before" "$(remote rev-parse master)"
expect_log 'The CI of the copy failed, and the pull request for it failed'

begin 'a manual failure without a pull request fails' "$WITH_TEST" failure
: > "$work/no-pull"
run 60 '' "$hash" master
expect 'the exit status' 1 "$status"
expect 'master' "$before" "$(remote rev-parse master)"
grep -qF 'The pull request for it failed' "$work/log" || fail 'the run ended before the pull request'

begin 'a conflict names the branch of an earlier run' "$WITH_TEST" success
echo 'three' > "$work/seed/file"
git -C "$work/seed" commit -q -a -m 'Conflict'
git -C "$work/seed" push -q origin master master:cherry-pick/5-to-master
run 60 5 '' ''
expect 'the exit status' 0 "$status"
expect 'the branch' "$before" "$(remote rev-parse cherry-pick/5-to-master)"
expect_log 'this run did not change it. The pick conflicted'

begin 'a branch of an earlier run does not change' "$WITH_TEST" failure
git -C "$work/seed" push -q origin master:cherry-pick/5-to-master
run 60 5 '' ''
expect 'the exit status' 0 "$status"
expect 'the branch' "$before" "$(remote rev-parse cherry-pick/5-to-master)"
expect_log 'An earlier run made this branch, and this run did not change it. The CI of the copy ended with'
grep -qF 'The pick is clean' "$work/gh.log" && fail 'the comment calls the pick of an earlier run clean'

begin 'the deletion leaves the branches of other runs' "$WITH_TEST" success
git -C "$work/seed" push -q origin HEAD:cherry-pick-test/5-to-master HEAD:cherry-pick-test/15-to-master \
  "HEAD:cherry-pick-test/${hash:0:12}-to-27.x" "HEAD:cherry-pick-test/${hash:0:12}-to-master"
git clone -q "$work/remote" "$work/clone"
clean_up 5 '' ''
clean_up '' "${hash:0:7}" master
expect 'the branches left' "$(printf '%s\n' cherry-pick-test/15-to-master "cherry-pick-test/${hash:0:12}-to-27.x" | sort)" \
  "$(remote for-each-ref --format='%(refname:short)' refs/heads/cherry-pick-test | sort)"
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
run 60 '' "${hash:0:7}" master
expect_pull_request "cherry-pick/${hash:0:12}-to-master"
expect 'the ledger line' "(cherry picked from commit $hash)" \
  "$(remote log -1 --format=%b "cherry-pick/${hash:0:12}-to-master")"
expect_log 'Co-authored-by: Ann <ann@example.com>'
expect_log 'pr edit https://pull/9 --add-assignee runner'

if [[ "$failures" -gt 0 ]]; then
  echo "$failures checks failed."
  exit 1
fi

echo 'Every case passed.'
