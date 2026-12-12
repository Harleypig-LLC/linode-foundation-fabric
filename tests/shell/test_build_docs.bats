#!/usr/bin/env bats
#
# bin/build-docs against a scratch tree, with terraform-docs stubbed. The
# stub reports version $TFDOCS_VERSION, logs each call to $CALLS, fails a
# call that passes --output-check when $TFDOCS_STALE is set, and fails any
# other call when $TFDOCS_FAIL is set.

bats_require_minimum_version 1.5.0

load ../helpers/common

#-----------------------------------------------------------------------------
setup() {
  make_repo "$BATS_TEST_TMPDIR/repo"
  mkdir -p modules/one modules/two .github/workflows
  printf 'env:\n  TERRAFORM_DOCS_VERSION: "0.25.1"\n' \
    > .github/workflows/ci.yml

  export CALLS=$BATS_TEST_TMPDIR/calls
  export TFDOCS_VERSION=v0.25.1
  export TFDOCS_STALE='' TFDOCS_FAIL=''

  # shellcheck disable=SC2016 # the stub expands these when it runs
  make_stub terraform-docs '
if [[ $1 == --version ]]; then
  echo "terraform-docs version $TFDOCS_VERSION abc1234 linux/amd64"
  exit 0
fi
echo "$*" >> "$CALLS"
[[ $1 == --output-check && -n $TFDOCS_STALE ]] && exit 1
[[ $1 != --output-check && -n $TFDOCS_FAIL ]] && exit 1
exit 0'

  build_docs=$REPO_ROOT/bin/build-docs
}

#-----------------------------------------------------------------------------
@test "--help prints usage and exits 0" {
  run -0 "$build_docs" --help
  [[ $output == Usage:* ]]
  [[ ! -e $CALLS ]]
}

@test "an unknown argument exits 2 and regenerates nothing" {
  run -2 "$build_docs" --chek
  [[ $output == Usage:* ]]
  [[ ! -e $CALLS ]]
}

@test "a second argument exits 2" {
  run -2 "$build_docs" --check extra
  [[ ! -e $CALLS ]]
}

@test "the pinned version regenerates every module" {
  run -0 "$build_docs"
  grep -qx -- '-c .terraform-docs.yml modules/one/' "$CALLS"
  grep -qx -- '-c .terraform-docs.yml modules/two/' "$CALLS"
}

@test "--check passes when nothing is stale" {
  run -0 "$build_docs" --check
  grep -qx -- '--output-check -c .terraform-docs.yml modules/one/' "$CALLS"
}

@test "--check fails on a stale README" {
  TFDOCS_STALE=1

  run -1 "$build_docs" --check
  [[ $output == *'modules/one/ README is stale'* ]]
}

@test "another terraform-docs version is refused before any write" {
  TFDOCS_VERSION=v0.20.0

  run -1 "$build_docs"
  [[ $output == *'terraform-docs is 0.20.0; .github/workflows/ci.yml pins 0.25.1'* ]]
  [[ ! -e $CALLS ]]
}

@test "a pin that cannot be read is refused" {
  printf 'env: {}\n' > .github/workflows/ci.yml

  run -1 "$build_docs" --check
  [[ $output == *'cannot find exactly one TERRAFORM_DOCS_VERSION'* ]]
  [[ ! -e $CALLS ]]
}

@test "a missing ci.yml is refused with exit 1 and a clear message" {
  rm .github/workflows/ci.yml

  run -1 "$build_docs" --check
  [[ $output == *'.github/workflows/ci.yml not found'* ]]
  [[ ! -e $CALLS ]]
}

@test "a terraform-docs failure while regenerating is not called stale" {
  TFDOCS_FAIL=1

  run -1 "$build_docs"
  [[ $output == *'terraform-docs: failed on modules/one/'* ]]
  [[ $output != *stale* ]]
}

@test "terraform-docs missing from PATH is refused" {
  rm "$STUB_DIR/terraform-docs"
  PATH=$STUB_DIR:/usr/bin:/bin

  run -1 "$build_docs"
  [[ $output == *'terraform-docs not found'* ]]
}
