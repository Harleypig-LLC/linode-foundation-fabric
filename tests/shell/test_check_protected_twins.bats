#!/usr/bin/env bats
#
# bin/check-protected-twins against a scratch tree of one pair,
# modules/vol and modules/vol_protected, in sync until a test changes it.

bats_require_minimum_version 1.5.0

load ../helpers/common

#-----------------------------------------------------------------------------
# Write one module's four files.
write_module() {
  mkdir -p "$1"
  printf 'variable "size" {\n  description = "Size in GB."\n}\n' \
    > "$1/variables.tf"
  printf 'output "id" {\n  description = "The id."\n  value = 1\n}\n' \
    > "$1/outputs.tf"
  printf 'terraform {\n  required_version = ">= 1.11"\n}\n' > "$1/provider.tf"
  printf 'resource "null" "this" {}\n' > "$1/main.tf"
}

#-----------------------------------------------------------------------------
setup() {
  make_repo "$BATS_TEST_TMPDIR/repo"
  write_module modules/vol
  write_module modules/vol_protected
  printf '# no declarations\n' > .protected-twins

  check=$REPO_ROOT/bin/check-protected-twins
}

#-----------------------------------------------------------------------------
@test "a tree in sync passes" {
  run -0 "$check"
  [[ $output == "1 protected twins in sync with their originals" ]]
}

@test "--help prints usage and exits 0" {
  run -0 "$check" --help
  [[ $output == Usage:* ]]
}

@test "an unknown argument exits 2" {
  run -2 "$check" --bogus
  [[ $output == Usage:* ]]
}

@test "--help with another argument exits 2" {
  run -2 "$check" --help extra
}

@test "an empty argument with another argument exits 2" {
  run -2 "$check" '' extra
}

@test "a line added to a twin's variables.tf fails, naming file and line" {
  echo '# drift' >> modules/vol_protected/variables.tf

  run -1 "$check"
  [[ $output == *'+== modules/vol_protected/variables.tf'* ]]
  [[ $output == *'++ # drift'* ]]
}

@test "a changed outputs.tf description fails" {
  sed -i 's/The id./The volume id./' modules/vol_protected/outputs.tf

  run -1 "$check"
  [[ $output == *'+== modules/vol_protected/outputs.tf'* ]]
}

@test "a changed provider.tf fails" {
  sed -i 's/1.11/1.12/' modules/vol_protected/provider.tf

  run -1 "$check"
  [[ $output == *'+== modules/vol_protected/provider.tf'* ]]
}

@test "a declared difference passes" {
  sed -i 's/Size in GB./Size in GB; never destroyed./' \
    modules/vol_protected/variables.tf

  cat > .protected-twins << 'EOF'
# the twin says it is never destroyed
== modules/vol_protected/variables.tf
-   description = "Size in GB."
+   description = "Size in GB; never destroyed."
EOF

  run -0 "$check"
}

@test "an undeclared line in a file that has declarations fails" {
  sed -i 's/Size in GB./Size in GB; never destroyed./' \
    modules/vol_protected/variables.tf
  echo '# drift' >> modules/vol_protected/variables.tf

  cat > .protected-twins << 'EOF'
== modules/vol_protected/variables.tf
-   description = "Size in GB."
+   description = "Size in GB; never destroyed."
EOF

  run -1 "$check"
  [[ $output == *'++ # drift'* ]]
}

@test "a stale declaration fails, with no empty diff line" {
  cat > .protected-twins << 'EOF'
== modules/vol_protected/variables.tf
- gone
+ also gone
EOF

  run -1 "$check"
  [[ $output == *'-== modules/vol_protected/variables.tf'* ]]

  local line

  for line in "${lines[@]}"; do
    [[ $line != '+' && $line != '-' ]]
  done
}

@test "an undeclared difference shows no empty '-' line" {
  echo '# drift' >> modules/vol_protected/variables.tf

  run -1 "$check"

  local line

  for line in "${lines[@]}"; do
    [[ $line != '+' && $line != '-' ]]
  done
}

@test "a twin with no original fails" {
  mkdir modules/nothing_protected

  run -1 "$check"
  [[ $output == *'modules/nothing_protected has no original'* ]]
}

@test "a twin missing provider.tf fails" {
  rm modules/vol_protected/provider.tf

  run -1 "$check"
  [[ $output == *'modules/vol_protected/provider.tf is missing'* ]]
}

@test "no protected twins at all fails rather than passing vacuously" {
  rm -r modules/vol_protected

  run -1 "$check"
  [[ $output == *'no modules/*_protected directories found'* ]]
}

@test "a missing declarations file fails" {
  rm .protected-twins

  run -1 "$check"
  [[ $output == *'.protected-twins not found'* ]]
}

@test "a variable block in the original's main.tf fails" {
  printf 'variable "extra" {}\n' >> modules/vol/main.tf

  run -1 "$check"
  [[ $output == *'modules/vol/main.tf declares a variable or output block'* ]]
}

@test "an output block in the twin's main.tf fails" {
  printf 'output "extra" {\n  value = 1\n}\n' >> modules/vol_protected/main.tf

  run -1 "$check"
  [[ $output == *'modules/vol_protected/main.tf declares a variable'* ]]
}

@test "a bare-label variable block in main.tf fails" {
  printf 'variable extra {}\n' >> modules/vol_protected/main.tf

  run -1 "$check"
  [[ $output == *'modules/vol_protected/main.tf declares a variable'* ]]
}

@test "a local named output or variable in main.tf passes" {
  printf 'locals {\n  output   = "x"\n  variable = "y"\n}\n' \
    | tee -a modules/vol/main.tf >> modules/vol_protected/main.tf

  run -0 "$check"
}

@test "a .tf file on one side only fails" {
  printf 'locals {}\n' > modules/vol/locals.tf

  run -1 "$check"
  [[ $output == *'modules/vol_protected/locals.tf is missing'* ]]
}

@test "an extra .tf file identical on both sides passes" {
  printf 'locals {}\n' > modules/vol/locals.tf
  cp modules/vol/locals.tf modules/vol_protected/locals.tf

  run -0 "$check"
}

@test "an extra .tf file that differs fails" {
  printf 'locals {}\n' > modules/vol/locals.tf
  printf 'locals { a = 1 }\n' > modules/vol_protected/locals.tf

  run -1 "$check"
  [[ $output == *'+== modules/vol_protected/locals.tf'* ]]
}

@test "the twin's main.tf may differ" {
  printf 'resource "null" "other" {}\n' >> modules/vol_protected/main.tf

  run -0 "$check"
}

@test "a final-newline difference in the twin is named" {
  printf '%s' "$(cat modules/vol_protected/provider.tf)" \
    > modules/vol_protected/provider.tf

  run -1 "$check"
  [[ $output == *'Note: modules/vol_protected/provider.tf has no final newline'* ]]
  [[ $output == *$'\n+- }\n++ }'* ]]
}

@test "a final-newline difference in the original prints on two lines" {
  printf '%s' "$(cat modules/vol/provider.tf)" > modules/vol/provider.tf

  run -1 "$check"
  [[ $output == *'Note: modules/vol/provider.tf has no final newline'* ]]
  [[ $output == *$'\n+- }\n++ }'* ]]
}

@test "declaration order does not depend on the locale" {
  if ! locale -a | grep -qix 'en_US.utf8'; then
    echo "precondition: the en_US.UTF-8 locale is not installed" >&2
    return 1
  fi

  # C order puts Zed before abc; en_US order puts abc first.
  local name

  rm -r modules/vol modules/vol_protected

  for name in Zed abc; do
    write_module "modules/$name"
    write_module "modules/${name}_protected"
    echo "# $name" >> "modules/${name}_protected/variables.tf"
  done

  cat > .protected-twins << 'EOF'
== modules/Zed_protected/variables.tf
+ # Zed
== modules/abc_protected/variables.tf
+ # abc
EOF

  LC_ALL=en_US.UTF-8 run -0 "$check"
}
