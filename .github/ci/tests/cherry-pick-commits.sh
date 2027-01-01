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

WORK="$(mktemp -d)"
export WORK
trap 'rm -rf "$WORK"' EXIT
FAILURES=0
CASE_NAME=""

export GIT_CONFIG_GLOBAL="$WORK/gitconfig" GIT_CONFIG_NOSYSTEM=1
git config --global user.name 'Bot'
git config --global user.email 'bot@example.com'
git config --global init.defaultBranch 26.x

mkdir "$WORK/bin"
cat > "$WORK/bin/gh" << 'STUB'
#!/usr/bin/env bash
set -e

printf '%s\n' "$*" >> "$WORK/gh.log"

FILTER='.'
PREVIOUS=''
for ARGUMENT in "$@"; do
  [[ "$PREVIOUS" == '--jq' ]] && FILTER="$ARGUMENT"
  PREVIOUS="$ARGUMENT"
done

# Takes the next answer from the list, and keeps the last one.
next_answer() {
  ANSWER=$(head -n 1 "$WORK/ci")
  if [[ "$(wc -l < "$WORK/ci")" -gt 1 ]]; then
    tail -n +2 "$WORK/ci" > "$WORK/ci.rest"
    mv "$WORK/ci.rest" "$WORK/ci"
  fi
}

case "$*" in
  *'/workflows/ci.yml/runs?'*)
    SHA=$(sed -E 's/.*head_sha=([0-9a-f]+).*/\1/' <<< "$*")
    # The run must belong to a commit that a test branch holds at this moment.
    git -C "$WORK/remote" for-each-ref --format='%(objectname) %(refname:short)' refs/heads/cherry-pick-test \
      | grep "^$SHA " >> "$WORK/tested"
    next_answer

    # A `late:` answer arrives after the time of the run, and a `slow:` answer after the time for a
    # run to start, so no case races the clock.
    case "$ANSWER" in
      late:*) ANSWER="${ANSWER#late:}"; sleep "$((WAIT_SECONDS + 1))" ;;
      slow:*) ANSWER="${ANSWER#slow:}"; sleep "$((START_SECONDS + 1))" ;;
      *) ;;
    esac

    if [[ "$ANSWER" == 'backup' ]]; then
      git -C "$WORK/seed" push -q --force origin 26.x:master-backup
      ANSWER='success'
    fi

    if [[ "$ANSWER" == 'moved' ]]; then
      git -C "$WORK/seed" pull -q origin master
      echo "$RANDOM$RANDOM" >> "$WORK/seed/other"
      git -C "$WORK/seed" add other
      git -C "$WORK/seed" commit -q -m 'A concurrent merge'
      git -C "$WORK/seed" push -q origin master
      ANSWER='success'
    fi

    case "$ANSWER" in
      error) echo '{"message":"Server Error"}'; exit 1 ;;
      none) JSON='{"workflow_runs":[]}' ;;
      running) JSON='{"workflow_runs":[{"id":7,"status":"in_progress","conclusion":null,"html_url":"https://run/7"}]}' ;;
      *) JSON='{"workflow_runs":[{"id":7,"status":"completed","conclusion":"'"$ANSWER"'","html_url":"https://run/7"}]}' ;;
    esac
    jq -r "$FILTER" <<< "$JSON"
    ;;
  *'/actions/runs/7/jobs'*)
    jq -r "$FILTER" <<< '{"jobs":[{"name":"Tools / PHPStan","conclusion":"success"},{"name":"Tools / PHPUnit","conclusion":"failure"},{"name":"Markdown","conclusion":"skipped"}]}'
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
chmod +x "$WORK/bin/gh"

fail() {
  local message="$1"

  echo "FAIL $CASE_NAME: $message"
  sed 's/^/    /' "$WORK/log"
  FAILURES=$((FAILURES + 1))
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

  grep -qF -- "$text" "$WORK/gh.log" || fail "no call to gh holds '$text'"
}

remote() {
  git -C "$WORK/remote" "$@"
}

# begin <name> <ci.yml push branches> <CI answer>...
begin() {
  CASE_NAME="$1"
  # Longer than a loaded runner needs. A case that waits for the limit sets a short one.
  START_LIMIT=300
  local branches="$2"
  shift 2

  rm -rf "$WORK/remote" "$WORK/seed" "$WORK/clone" "$WORK/no-pull"
  : > "$WORK/gh.log"
  : > "$WORK/tested"
  : > "$WORK/open-pull"
  printf '%s\n' "$@" > "$WORK/ci"

  git init -q --bare "$WORK/remote"
  git clone -q "$WORK/remote" "$WORK/seed" 2> /dev/null
  mkdir -p "$WORK/seed/.github/workflows"
  printf 'on:\n  push:\n    # Not read: cherry-pick-test/** in a comment.\n    branches: %s\n' "$branches" \
    > "$WORK/seed/.github/workflows/ci.yml"
  echo 'one' > "$WORK/seed/file"
  git -C "$WORK/seed" add -A
  git -C "$WORK/seed" commit -q -m 'Start'
  git -C "$WORK/seed" push -q origin HEAD:26.x HEAD:master
  echo 'two' > "$WORK/seed/file"
  git -C "$WORK/seed" commit -q -a --author 'Ann <ann@example.com>' -m '[Http] fix: Change the file (#5)'
  git -C "$WORK/seed" push -q origin 26.x
  MERGE_COMMIT=$(git -C "$WORK/seed" rev-parse HEAD)
  git -C "$WORK/seed" checkout -q -B master origin/master

  jq -n --arg hash "$MERGE_COMMIT" '{merged: true, base: {ref: "26.x"}, merge_commit_sha: $hash,
    title: "[Http] fix: Change the file", user: {login: "ann", id: 3, type: "User"},
    head: {ref: "fix/file"}, labels: [], body: ""}' > "$WORK/pull.json"
}

# clean_up <PR_NUMBER> <HASH> <DESTINATION>, as the last step of the workflow does
clean_up() {
  local number="$1"
  local commit="$2"
  local destination="$3"

  (
    cd "$WORK/clone"
    PR_NUMBER="$number" HASH="$commit" DESTINATION="$destination" bash "$SCRIPT" --delete-test-branches
  )
}

# run <WAIT_SECONDS> <PR_NUMBER> <HASH> <DESTINATION>, and sets MASTER_BEFORE and STATUS
run() {
  local wait_seconds="$1"
  local number="$2"
  local commit="$3"
  local destination="$4"

  MASTER_BEFORE=$(remote rev-parse master)
  git clone -q "$WORK/remote" "$WORK/clone"
  STATUS=0
  : > "$WORK/log"
  (
    cd "$WORK/clone"
    START_SECONDS="$START_LIMIT" PATH="$WORK/bin:$PATH" GH_REPO='o/r' GITHUB_ACTOR='runner' \
      SUPPORTED_VERSIONS='' VALID_BRANCH_PATTERN='^2([6-9]).x$' POLL_SECONDS=0 \
      WAIT_SECONDS="$wait_seconds" PR_NUMBER="$number" HASH="$commit" DESTINATION="$destination" bash "$SCRIPT"
  ) > "$WORK/log" 2>&1 || STATUS=$?
  clean_up "$number" "$commit" "$destination" >> "$WORK/log" 2>&1 || fail 'the deletion of the test branches failed'
}

expect_no_test_branch() {
  expect 'the test branch' '' "$(remote for-each-ref refs/heads/cherry-pick-test)"
}

expect_landed() {
  expect 'the exit status' 0 "$STATUS"
  expect 'the file on master' 'two' "$(remote show master:file)"
  expect 'the author' 'Ann' "$(remote log -1 --format=%an master)"
  expect 'the subject' '[Http] fix: Change the file (#5)' "$(remote log -1 --format=%s master)"
  expect_no_test_branch
}

# expect_pull_request <branch>
expect_pull_request() {
  local branch="$1"

  expect 'the exit status' 0 "$STATUS"
  expect 'master' "$MASTER_BEFORE" "$(remote rev-parse master)"
  expect_no_test_branch
  expect 'the branch subject' '[Http] fix: Change the file.' "$(remote log -1 --format=%s "$branch")"
  expect 'the branch author' 'Ann' "$(remote log -1 --format=%an "$branch")"
  expect_log "pr create --head $branch --base master --title [Http] fix: Change the file --body"
  expect_log '--label cherry-pick-conflict'
}

# hook <shell command>, which a push runs for each branch with the name of the branch in `$1`
hook() {
  local command="$1"

  printf '#!/usr/bin/env bash\n%s\n' "$command" > "$WORK/remote/hooks/update"
  chmod +x "$WORK/remote/hooks/update"
}

# refuse <branch pattern>, and refuse_once <branch pattern>
refuse() {
  local pattern="$1"

  hook "case \"\$1\" in $pattern) exit 1 ;; *) ;; esac"
}

refuse_once() {
  local pattern="$1"

  hook "case \"\$1\" in $pattern) [[ -e refused ]] || { touch refused; exit 1; } ;; *) ;; esac"
}

# Gives master a change that conflicts with the pick
add_conflict() {
  echo 'three' > "$WORK/seed/file"
  git -C "$WORK/seed" commit -q -a -m 'Conflict'
  git -C "$WORK/seed" push -q origin master
}

# add_branch <name> <file content>, which adds a version branch above 26.x
add_branch() {
  local name="$1"
  local content="$2"

  git -C "$WORK/seed" checkout -q -B "$name" origin/master
  if [[ "$content" != 'one' ]]; then
    echo "$content" > "$WORK/seed/file"
    git -C "$WORK/seed" commit -q -a -m "Content of $name"
  fi
  git -C "$WORK/seed" push -q origin "$name"
  git -C "$WORK/seed" checkout -q master
}

WITH_TEST="[ 'master', '*.x', 'cherry-pick-test/**' ]"
WITHOUT_TEST="[ 'master', '*.x' ]"

# A run that starts late, and a failed read, are not a missing run.
begin 'a pass lands the tested commit' "$WITH_TEST" none error running success
run 60 5 '' ''
expect_landed
expect 'the tested commit' "$(remote rev-parse master) cherry-pick-test/5-to-master" "$(sort -u "$WORK/tested")"
expect 'the count of reads' 4 "$(wc -l < "$WORK/tested" | tr -d ' ')"
expect_log 'after its CI passed'

begin 'a moved destination is tested again' "$WITH_TEST" moved moved success
run 60 5 '' ''
expect_landed
expect 'the count of tested commits' 3 "$(sort -u "$WORK/tested" | wc -l | tr -d ' ')"
expect 'the last tested commit' "$(remote rev-parse master) cherry-pick-test/5-to-master" "$(tail -n 1 "$WORK/tested")"
expect 'the count of concurrent merges' 2 "$(remote log --format=%s master | grep -c 'A concurrent merge')"

begin 'a failure opens a pull request' "$WITH_TEST" failure
run 60 5 '' ''
expect_pull_request 'cherry-pick/5-to-master'
expect 'the file on the branch' 'two' "$(remote show cherry-pick/5-to-master:file)"
# shellcheck disable=SC2016 # The backticks are Markdown.
expect_log '- `Tools / PHPUnit`'
expect_log 'The CI of the copy failed, finish it in https://pull/9'
expect_log 'pr edit https://pull/9 --add-assignee ann'
grep -qF 'PHPStan' "$WORK/gh.log" && fail 'the comment names a job that passed'

begin 'a cancelled run opens a pull request' "$WITH_TEST" cancelled
run 60 5 '' ''
expect_pull_request 'cherry-pick/5-to-master'

begin 'a timeout opens a pull request' "$WITH_TEST" late:running
run 10 5 '' ''
expect_pull_request 'cherry-pick/5-to-master'
expect_log 'The time for the copy ran out'
expect_log 'did not finish in the time that the job has. See https://run/7'

begin 'a run that never starts leaves time for the next branch' "$WITH_TEST" slow:none success
START_LIMIT=5
add_branch 27.x one
run 60 5 '' ''
expect_landed
expect 'the file on 27.x' 'one' "$(remote show 27.x:file)"
expect_log 'pr create --head cherry-pick/5-to-27.x --base 27.x'
expect_log 'GitHub started no CI run for the copy'
expect_log 'No CI started for the copy, finish it in https://pull/9'

begin 'a run that exists has the whole time' "$WITH_TEST" running slow:none running success
START_LIMIT=5
run 60 5 '' ''
expect_landed

begin 'a run that does not start before the time ends is named' "$WITH_TEST" late:none
run 10 5 '' ''
expect_pull_request 'cherry-pick/5-to-master'
expect_log 'The time for the copy ran out'
expect_log 'No CI run started for the copy in the time that the job has.'

begin 'a failed read is not a missing run' "$WITH_TEST" late:error
run 10 5 '' ''
expect_pull_request 'cherry-pick/5-to-master'
expect_log 'GitHub gave no answer'

begin 'a destination that keeps moving opens a pull request' "$WITH_TEST" late:moved
run 10 5 '' ''
expect 'the exit status' 0 "$STATUS"
expect 'the file on master' 'one' "$(remote show master:file)"
expect_no_test_branch
expect_log 'moved each time before a copy landed'
grep -qF 'started no CI run' "$WORK/gh.log" && fail 'the comment blames a missing run'

begin 'a repository without the line lands at once, also with no time left' "$WITHOUT_TEST" failure
run 0 5 '' ''
expect_landed
expect 'the tested commits' '' "$(cat "$WORK/tested")"
# shellcheck disable=SC2016 # The backticks are Markdown.
expect_log 'does not run on `cherry-pick-test/**`'

begin 'a destination that keeps moving ends the picks that run no test' "$WITHOUT_TEST" failure
# shellcheck disable=SC2016 # The hook expands them.
hook '[[ "$1" == refs/heads/master ]] || exit 0
git update-ref "$1" "$(git commit-tree -p "$1" -m "A concurrent merge" "$1^{tree}")"
# The second move ends the time of the run, so the case does not race the clock.
[[ -e moved ]] && sleep 11
touch moved
exit 1'
run 10 5 '' ''
expect 'the exit status' 0 "$STATUS"
expect 'the file on master' 'one' "$(remote show master:file)"
expect 'the tested commits' '' "$(cat "$WORK/tested")"
expect_log 'pr create --head cherry-pick/5-to-master --base master'
expect_log 'moved each time before a copy landed'
expect 'the count of concurrent merges' 2 "$(remote rev-list --count "$MASTER_BEFORE..master")"

# Each of these names the branch outside the push branches.
for OTHER_PLACE in \
  "$WITHOUT_TEST # cherry-pick-test/**" \
  "$WITHOUT_TEST"$'\n    branches-ignore: [ \'cherry-pick-test/**\' ]' \
  "$WITHOUT_TEST"$'\n    paths:\n    - cherry-pick-test/**' \
  "$WITHOUT_TEST"$'\n  pull_request:\n    branches: [ \'cherry-pick-test/**\' ]' \
  "$WITHOUT_TEST"$'\njobs:\n  push:\n    branches: [ \'cherry-pick-test/**\' ]'; do
  begin "a branch named in another place lands at once: $OTHER_PLACE" "$OTHER_PLACE" failure
  run 60 5 '' ''
  expect_landed
  expect 'the tested commits' '' "$(cat "$WORK/tested")"
done

# YAML allows the items of a list at the indent of its key.
for INDENT in '    ' '      '; do
  begin "a list with the indent '$INDENT' runs the test" \
    $'\n'"$INDENT- master"$'\n\n'"$INDENT# A comment"$'\n'"$INDENT- 'cherry-pick-test/**'"$'\n  pull_request:' success
  run 60 5 '' ''
  expect_landed
  expect_log 'after its CI passed'
done

begin 'a CI with no job for a push lands' "$WITH_TEST" skipped
run 60 5 '' ''
expect_landed
expect_log 'its CI runs no job on a push'

begin 'a conflict opens a pull request and runs no test' "$WITH_TEST" success
add_conflict
run 60 5 '' ''
expect_pull_request 'cherry-pick/5-to-master'
expect 'the tested commits' '' "$(cat "$WORK/tested")"
expect_log 'The pick conflicted'
# shellcheck disable=SC2016 # The backticks are Markdown.
expect_log '- `file`'

begin 'a change that is there already does not land' "$WITH_TEST" success
echo 'two' > "$WORK/seed/file"
git -C "$WORK/seed" commit -q -a -m 'Same change'
git -C "$WORK/seed" push -q origin master
run 60 5 '' ''
expect 'the exit status' 0 "$STATUS"
expect 'master' "$MASTER_BEFORE" "$(remote rev-parse master)"
expect_log 'Holds the change already'

begin 'a refused push fails' "$WITH_TEST" success
refuse 'refs/heads/master'
run 60 5 '' ''
expect 'the exit status' 1 "$STATUS"
expect 'master' "$MASTER_BEFORE" "$(remote rev-parse master)"
expect_no_test_branch
expect_log 'The pick failed'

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
echo 'https://pull/8' > "$WORK/open-pull"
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
expect 'the count of tested commits' 1 "$(sort -u "$WORK/tested" | wc -l | tr -d ' ')"

begin 'a test branch that no push reaches fails' "$WITH_TEST" success
refuse 'refs/heads/cherry-pick-test/*'
run 60 5 '' ''
expect 'the exit status' 1 "$STATUS"
expect 'master' "$MASTER_BEFORE" "$(remote rev-parse master)"
expect 'the tested commits' '' "$(cat "$WORK/tested")"
expect_log 'The pick failed'

begin 'a backup that no push reaches fails' "$WITH_TEST" success
refuse 'refs/heads/master-backup'
run 60 '' "$MERGE_COMMIT" master
expect 'the exit status' 1 "$STATUS"
expect 'master' "$MASTER_BEFORE" "$(remote rev-parse master)"
expect_no_test_branch

begin 'a failure without a pull request fails' "$WITH_TEST" failure
: > "$WORK/no-pull"
run 60 5 '' ''
expect 'the exit status' 1 "$STATUS"
expect 'master' "$MASTER_BEFORE" "$(remote rev-parse master)"
expect_log 'The CI of the copy failed, and the pull request for it failed'

begin 'a manual failure without a pull request fails' "$WITH_TEST" failure
: > "$WORK/no-pull"
run 60 '' "$MERGE_COMMIT" master
expect 'the exit status' 1 "$STATUS"
expect 'master' "$MASTER_BEFORE" "$(remote rev-parse master)"
grep -qF 'The pull request for it failed' "$WORK/log" || fail 'the run ended before the pull request'

begin 'a conflict names the branch of an earlier run' "$WITH_TEST" success
add_conflict
git -C "$WORK/seed" push -q origin master:cherry-pick/5-to-master
run 60 5 '' ''
expect 'the exit status' 0 "$STATUS"
expect 'the branch' "$MASTER_BEFORE" "$(remote rev-parse cherry-pick/5-to-master)"
expect_log 'this run did not change it. The pick conflicted'

begin 'a branch of an earlier run does not change' "$WITH_TEST" failure
git -C "$WORK/seed" push -q origin master:cherry-pick/5-to-master
run 60 5 '' ''
expect 'the exit status' 0 "$STATUS"
expect 'the branch' "$MASTER_BEFORE" "$(remote rev-parse cherry-pick/5-to-master)"
expect_log 'An earlier run made this branch, and this run did not change it. The CI of the copy ended with'
grep -qF 'The pick is clean' "$WORK/gh.log" && fail 'the comment calls the pick of an earlier run clean'

begin 'an open pull request of an earlier run stays as it is' "$WITH_TEST" failure
echo 'https://pull/8' > "$WORK/open-pull"
git -C "$WORK/seed" push -q origin master:cherry-pick/5-to-master
run 60 5 '' ''
expect 'the exit status' 0 "$STATUS"
expect 'the branch' "$MASTER_BEFORE" "$(remote rev-parse cherry-pick/5-to-master)"
expect_log 'The CI of the copy failed, finish it in https://pull/8'
grep -qF 'pr create' "$WORK/gh.log" && fail 'the run opens a second pull request'

begin 'a conflict without a pull request fails' "$WITH_TEST" success
add_conflict
: > "$WORK/no-pull"
run 60 5 '' ''
expect 'the exit status' 1 "$STATUS"
expect 'master' "$MASTER_BEFORE" "$(remote rev-parse master)"
expect_log 'Conflict, and the pull request for it failed'

begin 'a manual run that conflicts opens no pull request' "$WITH_TEST" success
add_conflict
run 60 '' "$MERGE_COMMIT" master
expect 'the exit status' 1 "$STATUS"
expect 'master' "$MASTER_BEFORE" "$(remote rev-parse master)"
expect 'the calls to gh' '' "$(cat "$WORK/gh.log")"
grep -qF 'conflicts with master' "$WORK/log" || fail 'the log does not name the conflict'

begin 'a manual run of a change that is there already passes' "$WITH_TEST" success
git -C "$WORK/seed" push -q origin 26.x:master
run 60 '' "$MERGE_COMMIT" master
expect 'the exit status' 0 "$STATUS"
expect 'master' "$MASTER_BEFORE" "$(remote rev-parse master)"
grep -qF 'master holds the change' "$WORK/log" || fail 'the log does not say that the change is there'

begin 'a manual run refuses another branch' "$WITH_TEST" success
add_branch other one
run 60 '' "$MERGE_COMMIT" other
expect 'the exit status' 1 "$STATUS"
expect 'the file on other' 'one' "$(remote show other:file)"
expect 'the tested commits' '' "$(cat "$WORK/tested")"
grep -qF 'other does not match' "$WORK/log" || fail 'the log does not name the branch'

begin 'the deletion leaves the branches of other runs' "$WITH_TEST" success
git -C "$WORK/seed" push -q origin HEAD:cherry-pick-test/5-to-master HEAD:cherry-pick-test/15-to-master \
  "HEAD:cherry-pick-test/${MERGE_COMMIT:0:12}-to-27.x" "HEAD:cherry-pick-test/${MERGE_COMMIT:0:12}-to-master"
git clone -q "$WORK/remote" "$WORK/clone"
clean_up 5 '' ''
clean_up '' "${MERGE_COMMIT:0:7}" master
expect 'the branches left' "$(printf '%s\n' cherry-pick-test/15-to-master "cherry-pick-test/${MERGE_COMMIT:0:12}-to-27.x" | sort)" \
  "$(remote for-each-ref --format='%(refname:short)' refs/heads/cherry-pick-test | sort)"
mv "$WORK/remote" "$WORK/gone"
clean_up 15 '' '' > "$WORK/log" 2>&1 || fail 'a deletion that cannot run fails the job'
grep -q '^::warning::' "$WORK/log" || fail 'a deletion that cannot run gives no warning'
rm -rf "$WORK/gone"

begin 'the backup of a manual run holds a concurrent merge' "$WITH_TEST" moved success
run 60 '' "$MERGE_COMMIT" master
expect_landed
expect 'the backup' "$(remote rev-parse master~1)" "$(remote rev-parse master-backup)"

begin 'another manual run can write the backup during the wait' "$WITH_TEST" backup
run 60 '' "$MERGE_COMMIT" master
expect_landed
expect 'the backup' "$MASTER_BEFORE" "$(remote rev-parse master-backup)"

begin 'a manual run lands the tested commit' "$WITH_TEST" success
run 60 '' "$MERGE_COMMIT" master
expect_landed
expect 'the tested commit' "$(remote rev-parse master) cherry-pick-test/${MERGE_COMMIT:0:12}-to-master" "$(cat "$WORK/tested")"
expect 'the backup' "$MASTER_BEFORE" "$(remote rev-parse master-backup)"

begin 'a manual run opens a pull request for a failure' "$WITH_TEST" failure
run 60 '' "${MERGE_COMMIT:0:7}" master
expect_pull_request "cherry-pick/${MERGE_COMMIT:0:12}-to-master"
expect 'the ledger line' "(cherry picked from commit $MERGE_COMMIT)" \
  "$(remote log -1 --format=%b "cherry-pick/${MERGE_COMMIT:0:12}-to-master")"
expect_log 'Co-authored-by: Ann <ann@example.com>'
expect_log 'pr edit https://pull/9 --add-assignee runner'

if [[ "$FAILURES" -gt 0 ]]; then
  echo "$FAILURES checks failed."
  exit 1
fi

echo 'Every case passed.'
