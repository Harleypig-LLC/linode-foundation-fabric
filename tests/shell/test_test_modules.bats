#!/usr/bin/env bats
#
# bin/test-modules against a scratch tree, with terraform and tofu stubbed.
# Each stub logs its calls to $CALLS (tofu's prefixed "tofu "), fails the
# subcommand named in $TF_FAIL, and prints $TF_SUMMARY as the test run's
# summary line. On a test run it first prints $TF_MARKER and sleeps
# $TF_SLEEP seconds, where those are set.

bats_require_minimum_version 1.5.0

load ../helpers/common

#-----------------------------------------------------------------------------
setup() {
  make_repo "$BATS_TEST_TMPDIR/repo"
  mkdir -p modules/one/tests modules/two/tests examples/three/tests
  touch modules/one/tests/a.tftest.hcl modules/two/tests/a.tftest.hcl
  touch examples/three/tests/a.tftest.hcl

  export CALLS=$BATS_TEST_TMPDIR/calls
  export TF_FAIL=''
  export TF_SUMMARY='Success! 3 passed, 0 failed.'
  export TF_MARKER='' TF_SLEEP=''

  # The script's temporary file goes here, and teardown checks it is gone.
  export TMPDIR=$BATS_TEST_TMPDIR/tmp
  mkdir "$TMPDIR"

  # Only the subcommand after -chdir matters here.
  # shellcheck disable=SC2016 # the stub expands these when it runs
  make_stub terraform "$(stub_body '')"
  # shellcheck disable=SC2016
  make_stub tofu "$(stub_body 'tofu ')"

  unset GITHUB_ACTIONS TEST_MODULES_BIN
  run_modules=$REPO_ROOT/bin/test-modules
}

#-----------------------------------------------------------------------------
# The body of a terraform-like stub whose calls are logged with prefix $1.
stub_body() {
  # shellcheck disable=SC2016 # the stub expands these when it runs
  printf 'echo "%s$*" >> "$CALLS"\n' "$1"
  # shellcheck disable=SC2016
  echo '
if [[ $2 == test ]]; then
  [[ -n $TF_MARKER ]] && echo "$TF_MARKER"
  [[ -n $TF_SLEEP ]] && sleep "$TF_SLEEP"
fi
[[ $2 == "$TF_FAIL" ]] && exit 1
[[ $2 == test ]] && echo "$TF_SUMMARY"
exit 0'
}

#-----------------------------------------------------------------------------
teardown() {
  local left

  left=$(find "$TMPDIR" -mindepth 1)

  if [[ -n $left ]]; then
    echo "left in TMPDIR: $left" >&2
    return 1
  fi
}

#-----------------------------------------------------------------------------
@test "every directory passes when each has tests that ran" {
  run -0 "$run_modules"

  [[ $(grep -c ' test ' "$CALLS") -eq 3 ]]
  grep -qx -- '-chdir=modules/one/ init -input=false' "$CALLS"
  grep -qx -- '-chdir=examples/three/ test -no-color' "$CALLS"
}

@test "--help prints usage and exits 0" {
  run -0 "$run_modules" --help
  [[ $output == Usage:* ]]
}

@test "an unknown option exits 2" {
  run -2 "$run_modules" --bogus
  [[ $output == Usage:* ]]
}

@test "a directory with no tests/*.tftest.hcl fails before init" {
  rm -r modules/two/tests

  run -1 "$run_modules"
  [[ $output == *'modules/two/ has no tests/*.tftest.hcl'* ]]
  run ! grep -q 'chdir=modules/two/' "$CALLS"
}

@test "an option after a directory exits 2" {
  run -2 "$run_modules" modules/one --bogus
  [[ $output == Usage:* ]]
  [[ ! -e $CALLS ]]
}

@test "a test file with no run block (0 passed) fails" {
  TF_SUMMARY='Success! 0 passed, 0 failed.'

  run -1 "$run_modules" modules/one
  [[ $output == *'modules/one/ ran no tests'* ]]
}

@test "a failed terraform test fails" {
  TF_FAIL='test'

  run -1 "$run_modules" modules/one
  [[ $output == *'modules/one/: test failed'* ]]
}

@test "a failed init fails before validate" {
  TF_FAIL=init

  run -1 "$run_modules" modules/one
  [[ $output == *'modules/one/: init failed'* ]]
  run ! grep -q ' validate' "$CALLS"
}

@test "a failed validate fails before test" {
  TF_FAIL=validate

  run -1 "$run_modules" modules/one
  [[ $output == *'modules/one/: validate failed'* ]]
  run ! grep -q ' test ' "$CALLS"
}

@test "named directories are the only ones run" {
  run -0 "$run_modules" modules/two

  [[ $(wc -l < "$CALLS") -eq 3 ]]
  run ! grep -q 'modules/one' "$CALLS"
}

@test "a named path that is not a directory fails" {
  run -1 "$run_modules" modules/nope
  [[ $output == *'modules/nope is not a directory'* ]]
}

@test "no directories at all fails rather than passing vacuously" {
  rm -r modules examples

  run -1 "$run_modules"
  [[ $output == *'no directories to test'* ]]
}

@test "under Actions a refusal closes its log group before the error" {
  rm -r modules/two/tests

  GITHUB_ACTIONS=true run -1 "$run_modules" modules/two
  [[ ${lines[0]} == '::group::modules/two/' ]]
  [[ ${lines[1]} == '::endgroup::' ]]
  [[ ${lines[2]} == '::error::modules/two/ has no tests/*.tftest.hcl' ]]
}

@test "under Actions a passing directory opens and closes its group" {
  GITHUB_ACTIONS=true run -0 "$run_modules" modules/one
  [[ ${lines[0]} == '::group::modules/one/' ]]
  [[ ${lines[-1]} == '::endgroup::' ]]
}

@test "under Actions a failed test's output prints before its group closes" {
  TF_FAIL='test'
  TF_MARKER='MARKER: the failing run said this'

  GITHUB_ACTIONS=true run -1 "$run_modules" modules/one

  local i marker=-1 end=-1

  for i in "${!lines[@]}"; do
    [[ ${lines[i]} == "$TF_MARKER" ]] && marker=$i
    [[ ${lines[i]} == '::endgroup::' ]] && end=$i
  done

  ((marker >= 0 && end > marker))
}

@test "a test run interrupted mid-way keeps the output it streamed" {
  TF_MARKER='MARKER: printed before the hang'
  TF_SLEEP=3

  run timeout -s TERM 1 "$run_modules" modules/one
  [[ $output == *"$TF_MARKER"* ]]
}

@test "TEST_MODULES_BIN=tofu runs every step under tofu, not terraform" {
  TEST_MODULES_BIN=tofu run -0 "$run_modules"

  [[ $(grep -c '^tofu .* test ' "$CALLS") -eq 3 ]]
  grep -qx -- 'tofu -chdir=modules/one/ init -input=false' "$CALLS"
  grep -qx -- 'tofu -chdir=examples/three/ validate' "$CALLS"
  run ! grep -qv '^tofu ' "$CALLS"
}

@test "an empty TEST_MODULES_BIN runs terraform" {
  TEST_MODULES_BIN='' run -0 "$run_modules" modules/one

  grep -qx -- '-chdir=modules/one/ test -no-color' "$CALLS"
  run ! grep -q '^tofu ' "$CALLS"
}

@test "a TEST_MODULES_BIN that is not a command exits 2 before any run" {
  TEST_MODULES_BIN=no-such-tofu run -2 "$run_modules"

  [[ $output == *'no-such-tofu: command not found'* ]]
  [[ ! -e $CALLS ]]
}

@test "under tofu a directory with no tests/*.tftest.hcl fails before init" {
  rm modules/two/tests/a.tftest.hcl
  touch modules/two/tests/a.tofutest.hcl

  TEST_MODULES_BIN=tofu run -1 "$run_modules" modules/two
  [[ $output == *'modules/two/ has no tests/*.tftest.hcl'* ]]
  [[ ! -e $CALLS ]]
}

@test "under tofu a test file with no run block (0 passed) fails" {
  TF_SUMMARY='Success! 0 passed, 0 failed.'

  TEST_MODULES_BIN=tofu run -1 "$run_modules" modules/one
  [[ $output == *'modules/one/ ran no tests'* ]]
  grep -qx -- 'tofu -chdir=modules/one/ test -no-color' "$CALLS"
}

@test "under tofu a failed test fails" {
  TF_FAIL='test'

  TEST_MODULES_BIN=tofu run -1 "$run_modules" modules/one
  [[ $output == *'modules/one/: test failed'* ]]
  grep -qx -- 'tofu -chdir=modules/one/ test -no-color' "$CALLS"
}

@test "a .tofutest.hcl that declares the same runs as its twin passes" {
  printf 'run "a" {}\nrun "b" {}\n' > modules/one/tests/a.tftest.hcl
  printf '# header\nrun "a" {}\nrun "b" {}\n' > modules/one/tests/a.tofutest.hcl

  run -0 "$run_modules" modules/one
}

@test "a .tofutest.hcl with no .tftest.hcl beside it fails before init" {
  touch modules/one/tests/b.tofutest.hcl

  run -1 "$run_modules" modules/one
  [[ $output == *'modules/one/tests/b.tofutest.hcl has no b.tftest.hcl beside it'* ]]
  [[ ! -e $CALLS ]]
}

@test "a .tofutest.hcl whose runs differ from its twin fails before init" {
  printf 'run "a" {}\nrun "b" {}\n' > modules/one/tests/a.tftest.hcl
  printf 'run "a" {}\n' > modules/one/tests/a.tofutest.hcl

  TEST_MODULES_BIN=tofu run -1 "$run_modules" modules/one
  [[ $output == *'a.tofutest.hcl and a.tftest.hcl declare different runs'* ]]
  [[ ! -e $CALLS ]]
}
