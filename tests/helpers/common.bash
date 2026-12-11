# Shared helpers for the bats suites under tests/shell/. Load with
# `load ../helpers/common`.

# The repository under test, resolved from this file rather than from the
# test's depth.
# shellcheck disable=SC2034 # read by the suites that load this file
REPO_ROOT=$(cd "${BASH_SOURCE[0]%/*}/../.." && pwd)

#-----------------------------------------------------------------------------
# Create an empty git repository at $1 and cd into it. The scripts under
# test find their root with git rev-parse, and none of them commits.
make_repo() {
  mkdir -p "$1"
  git -C "$1" init -q
  cd "$1" || return 1
}

#-----------------------------------------------------------------------------
# Write an executable stub for command $1 into $STUB_DIR, with body $2, and
# put $STUB_DIR first on PATH.
make_stub() {
  STUB_DIR=${STUB_DIR:-$BATS_TEST_TMPDIR/stubs}
  mkdir -p "$STUB_DIR"

  printf '#!/usr/bin/env bash\n%s\n' "$2" > "$STUB_DIR/$1"
  chmod +x "$STUB_DIR/$1"

  case :$PATH: in
    *:"$STUB_DIR":*) ;;
    *) PATH=$STUB_DIR:$PATH ;;
  esac
}
