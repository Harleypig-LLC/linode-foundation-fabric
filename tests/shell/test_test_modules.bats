#!/usr/bin/env bats
#
# bin/test-modules against a scratch tree, with terraform and tofu stubbed.
# Each stub logs its calls to $CALLS (tofu's prefixed "tofu "), fails the
# subcommand named in $TF_FAIL, and prints $TF_SUMMARY as the test run's
# summary line. On a test run it first prints $TF_MARKER and sleeps
# $TF_SLEEP seconds, and last prints $TF_TEARDOWN, where those are set. On
# an init with a floor_override.tf it logs "pin " and the version in every
# such file in the tree, since a directory may load any other, and writes a
# lock file recording $TF_RESOLVED, or that version when unset. As the real
# commands do, an init without -upgrade keeps to a lock file already there;
# the stub then logs "held ".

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
  export TF_MARKER='' TF_SLEEP='' TF_TEARDOWN='' TF_RESOLVED=''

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
dir=${1#-chdir=}
if [[ $2 == init && -f $dir.terraform.lock.hcl && " $* " != *" -upgrade "* ]]; then
  echo "held $dir" >> "$CALLS"
fi
if [[ $2 == init && -f ${dir}floor_override.tf ]]; then
  pin=$(grep -rh version --include=floor_override.tf . | cut -d \" -f 2)
  echo "pin $pin" >> "$CALLS"
  {
    echo "provider \"registry.example/linode/linode\" {"
    echo "  version = \"${TF_RESOLVED:-$pin}\""
    echo "}"
  } > "$dir.terraform.lock.hcl"
fi
if [[ $2 == test ]]; then
  [[ -n $TF_MARKER ]] && echo "$TF_MARKER"
  [[ -n $TF_SLEEP ]] && sleep "$TF_SLEEP"
fi
[[ $2 == "$TF_FAIL" ]] && exit 1
[[ $2 == test ]] && echo "$TF_SUMMARY"
[[ $2 == test && -n $TF_TEARDOWN ]] && echo "$TF_TEARDOWN"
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
  grep -qx -- '-chdir=modules/one/ init -input=false -upgrade' "$CALLS"
  grep -qx -- '-chdir=examples/three/ test -no-color' "$CALLS"
}

@test "a lock file left by an earlier run does not hold init, under either tool" {
  local bin

  echo 'an older lock' > modules/one/.terraform.lock.hcl

  for bin in terraform tofu; do
    TEST_MODULES_BIN=$bin run -0 "$run_modules" modules/one
    grep -q 'chdir=modules/one/ init ' "$CALLS"
    run ! grep -q '^held ' "$CALLS"
  done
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
  grep -qx -- 'tofu -chdir=modules/one/ init -input=false -upgrade' "$CALLS"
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

@test "a .tofutest.hcl differing only as a twin may passes" {
  printf 'run "a" {\n  command = plan\n}\n' > modules/one/tests/a.tftest.hcl
  printf '%s\n' '# header' '' 'run "a" {' '  override_during = plan' \
    '  command   =   plan' '' '  override_resource {' \
    '    target = linode_x.this' '    values = {}' '  }' '}' \
    > modules/one/tests/a.tofutest.hcl

  run -0 "$run_modules" modules/one
}

# shellcheck disable=SC2030 # each test has its own $output
@test "a .tofutest.hcl with no .tftest.hcl beside it fails before init" {
  touch modules/one/tests/b.tofutest.hcl

  run -1 "$run_modules" modules/one
  [[ $output == *'modules/one/tests/b.tofutest.hcl has no b.tftest.hcl beside it'* ]]
  [[ ! -e $CALLS ]]
}

#-----------------------------------------------------------------------------
# Write a.tftest.hcl from $1 and its twin from $2, run under tofu, and
# expect the twin refused before init.
# shellcheck disable=SC2031 # $output is the run just above, in this shell
twin_refused() {
  printf '%b' "$1" > modules/one/tests/a.tftest.hcl
  printf '%b' "$2" > modules/one/tests/a.tofutest.hcl

  TEST_MODULES_BIN=tofu run -1 "$run_modules" modules/one
  [[ $output == *'a.tofutest.hcl differs from a.tftest.hcl beyond what a twin may'* ]]
  [[ ! -e $CALLS ]]
}

@test "a .tofutest.hcl missing a run fails before init" {
  twin_refused 'run "a" {}\nrun "b" {}\n' 'run "a" {}\n'
}

@test "a .tofutest.hcl with its runs in another order fails before init" {
  twin_refused 'run "a" {}\nrun "b" {}\n' 'run "b" {}\nrun "a" {}\n'
}

@test "a .tofutest.hcl with a renamed run fails before init" {
  twin_refused 'run "a" {}\nrun "b" {}\n' 'run "a" {}\nrun "c" {}\n'
}

@test "a .tofutest.hcl with a changed assertion fails before init" {
  twin_refused 'run "a" {\n  assert {\n    condition = var.x == 1\n  }\n}\n' \
    'run "a" {\n  assert {\n    condition = true\n  }\n}\n'
}

@test "a .tofutest.hcl with an override that sets values fails before init" {
  twin_refused 'run "a" {\n}\n' \
    'run "a" {\n  override_resource {\n    target = linode_x.this\n    values = { id = "1" }\n  }\n}\n'
}

@test "a failed teardown fails, though the test command passed" {
  TF_TEARDOWN='OpenTofu encountered an error destroying resources created'

  TEST_MODULES_BIN=tofu run -1 "$run_modules" modules/one
  [[ $output == *'modules/one/: teardown failed'* ]]
}

@test "under tofu a known directory's failed teardown passes" {
  mkdir -p modules/linode_instance_protected/tests
  touch modules/linode_instance_protected/tests/a.tftest.hcl
  TF_TEARDOWN='OpenTofu encountered an error destroying resources created'

  TEST_MODULES_BIN=tofu run -0 "$run_modules" \
    modules/linode_instance_protected
}

@test "under terraform a known directory's failed teardown fails" {
  mkdir -p modules/linode_instance_protected/tests
  touch modules/linode_instance_protected/tests/a.tftest.hcl
  TF_TEARDOWN='Terraform encountered an error destroying resources created'

  run -1 "$run_modules" modules/linode_instance_protected
  [[ $output == *'teardown failed'* ]]
}

#-----------------------------------------------------------------------------
# Write directory $1's provider.tf with the linode version line $2.
write_provider() {
  printf '%s\n' 'terraform {' '  required_providers {' '    linode = {' \
    '      source  = "linode/linode"' "      $2" '    }' '  }' '}' \
    > "$1/provider.tf"
}

#-----------------------------------------------------------------------------
# Every file in the scratch repository, ignored ones included, with its
# checksum.
tree_state() {
  find . -path ./.git -prune -o -type f -exec sha256sum {} + | sort -k 2
}

@test "--floor pins each directory to its own constraint's oldest release" {
  write_provider modules/one 'version = "~> 4.7"'
  write_provider modules/two 'version = "~> 4.10"'

  run -0 "$run_modules" --floor modules/one modules/two

  [[ $(grep '^pin ' "$CALLS") == $'pin 4.7.0\npin 4.10.0' ]]
  [[ $(grep -c ' test ' "$CALLS") -eq 2 ]]
  [[ $output == *'modules/one/: testing at its floor, linode/linode 4.7.0'* ]]
}

@test "--floor lifts one directory's pin before the next runs" {
  write_provider modules/one 'version = "~> 4.7"'
  write_provider examples/three 'version = "~> 4.10"'

  run -0 "$run_modules" --floor modules/one examples/three
  [[ $(grep '^pin ' "$CALLS") == $'pin 4.7.0\npin 4.10.0' ]]
}

@test "--floor runs under TEST_MODULES_BIN" {
  write_provider modules/one 'version = "~> 4.7"'

  TEST_MODULES_BIN=tofu run -0 "$run_modules" --floor modules/one

  grep -qx 'pin 4.7.0' "$CALLS"
  grep -q '^tofu .* test ' "$CALLS"
  run ! grep -q '^-chdir' "$CALLS"
}

@test "without --floor nothing is pinned" {
  write_provider modules/one 'version = "~> 4.7"'

  run -0 "$run_modules" modules/one
  run ! grep -q '^pin ' "$CALLS"
}

@test "--floor refuses a resolved release that is not the floor" {
  write_provider modules/one 'version = "~> 4.7"'
  TF_RESOLVED=4.11.0

  run -1 "$run_modules" --floor modules/one
  [[ $output == *'modules/one/: resolved linode/linode 4.11.0, not its floor 4.7.0'* ]]
  run ! grep -q ' test ' "$CALLS"
}

@test "--floor refuses a constraint with no derivable floor, before init" {
  local version

  for version in 'version = ">= 4.7"' 'version = "~> 4.7.1"' \
    'version = "~> 4.7, != 4.8.0"' '# version = "~> 4.7"'; do
    write_provider modules/one "$version"

    run -1 "$run_modules" --floor modules/one
    [[ $output == *'modules/one/: no floor in its linode constraint'* ]]
    [[ ! -e $CALLS ]]
  done
}

@test "--floor refuses a directory with no linode constraint, before init" {
  run -1 "$run_modules" --floor modules/one
  [[ $output == *'no floor in its linode constraint (none found)'* ]]
  [[ ! -e $CALLS ]]
}

@test "--floor leaves the tree, lock file included, as it was" {
  local before fail want

  write_provider modules/one 'version = "~> 4.7"'
  echo 'a newer lock' > modules/one/.terraform.lock.hcl
  before=$(tree_state)

  for fail in '' init validate 'test'; do
    want=1
    [[ -n $fail ]] || want=0

    TF_FAIL=$fail run "-$want" "$run_modules" --floor modules/one
    grep -qx 'pin 4.7.0' "$CALLS"
    [[ $(tree_state) == "$before" ]]
  done
}

@test "--floor refuses a path that would reach past its copy" {
  local before dir

  write_provider modules/one 'version = "~> 4.7"'
  before=$(tree_state)

  for dir in "$PWD/modules/one" modules/../modules/one ../repo/modules/one; do
    run -1 "$run_modules" --floor "$dir"
    [[ $output == *'--floor needs a path relative to the repository root, with no ".."'* ]]
    [[ $(tree_state) == "$before" ]]
  done
}

@test "--floor interrupted mid-test leaves the tree as it was" {
  local before

  write_provider modules/one 'version = "~> 4.7"'
  before=$(tree_state)
  TF_MARKER='MARKER: the test had started'
  TF_SLEEP=3

  run timeout -s TERM 1 "$run_modules" --floor modules/one
  [[ $output == *"$TF_MARKER"* ]]
  [[ $(tree_state) == "$before" ]]
}
