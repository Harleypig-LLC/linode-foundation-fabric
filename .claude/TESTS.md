# linode-foundation-fabric Test Layout

The general testing bar in the maintainer's agent guidance (success and
failure paths, a regression test per bug) applies here; this file records what
exists here and how to run it.

## Terraform tests: credential-free, against a mock provider

Every module has `tests/*.tftest.hcl` using Terraform's native `terraform
test` framework with `mock_provider "linode"`. Almost every run is
`command = plan`; the `protected.tftest.hcl` of `linode_instance_protected`
and `linode_instance_disk_protected` also apply, against the mock, to put an
instance in the test's in-memory state. Either way this needs **no Linode
credentials** and creates **no real infrastructure** — it is what gates
`master`. Real-infrastructure testing is
the consuming root configuration's job, not this library's.

`terraform init` fetches the `linode/linode` provider schema from the Registry
(no token — a plain provider download). `mock_provider` then supplies
behavior, and neither a plan nor an apply against it creates resources.

## The same tests under OpenTofu

`tofu test` reads the same `*.tftest.hcl` files, and every module and example
passes under it: CI's `opentofu` job runs them at OpenTofu 1.13.14, beside
the `terraform` job at the newest Terraform 1.x. One set of test files
serves both tools wherever they agree, and three differences shaped it:

- **Plan-time mock values.** Terraform's mock leaves a computed attribute
  unknown at plan unless asked with `override_during = plan`; OpenTofu's
  fills it at plan, a random string for a string. A computed id that
  reaches a number (a `tonumber`, or a numeric input of the next module)
  therefore gets a numeric `mock_resource` default, which Terraform ignores
  at plan.
- **`override_during`** exists only in Terraform, and OpenTofu refuses it.
- **A mock value for a configured attribute** is ignored by Terraform and
  refused by OpenTofu.

The last two cannot share a file, so a test that needs them has an OpenTofu
twin, `tests/NAME.tofutest.hcl`, which OpenTofu reads in place of
`NAME.tftest.hcl` (Terraform ignores it). A twin drops every
`override_during` line and, in a run that configures a mocked attribute,
adds an `override_resource` with no values. Comments aside, nothing else may
differ: `bin/test-modules` compares the two with those differences set
aside, under both tools. Change a test with a twin in both files.
"Twin" is also this repository's word for a `_protected` copy of a module;
the two senses are unrelated.

One cost of that override: in `linode_firewall`'s twin, the three
`*_empty_is_enforced` runs cannot fail, because the attribute plans as an
empty set whether the module sends `[]` or nothing. The `terraform` job is
their coverage; the twin marks them.

OpenTofu cannot tear down the apply-based tests of
`linode_instance_protected` and `linode_instance_disk_protected`: its
cleanup honours `prevent_destroy`, where Terraform's does not (seen on
1.13.14 in both directories as `Resource instance cannot be destroyed`). It
prints the error, leaves an `errored_test.tfstate` (ignored by git) in the
module directory, and still reports success. `bin/test-modules` refuses a
teardown failure anywhere else, and in those two directories under
Terraform; see the comment beside `TOFU_VERSION` in `ci.yml` before bumping
past 1.13.

## What is tested

Per module: a valid `command = plan` run (asserting the resource plans and key
inputs pass through), plus an `expect_failures` run for **each** input
`validation` block — so every validator has a failing-input regression case.

Per composed example under `examples/`: a `command = plan` run of the whole
composition, so the modules keep fitting together. `examples/dns` composes the
domain, record and reverse DNS modules; `examples/linode_interfaces` composes
a server on Linode Interfaces from the instance, firewall, interface, disk and
config modules. Its test also asserts that the config profile boots the GRUB 2
kernel and that the public interface carries the firewall.

## At the oldest provider release

`bin/test-modules` without `--floor` resolves the newest `linode/linode`
release the constraints admit. `bin/test-modules --floor` runs the same init,
validate and tests at the oldest one: a directory that declares `~> X.Y` runs
at exactly `X.Y.0`. CI does both, under each tool.

- **What a pass proves:** every resource and argument the module uses exists
  in that release's schema, and the tests pass there against the mock.
- **What it does not:** how that release behaves against the live API, or
  anything about the releases between the floor and the newest.

The run happens in a temporary copy of the working tree, uncommitted changes
included, and writes nothing to the tree. The script reads the installed
version back from the lock file and refuses a mismatch. It accepts only a
directory with a single `linode` constraint of the form `~> X.Y`.
`CONVENTIONS.md` says how a module's floor is lowered.

## Running

```sh
# One module (init fetches the provider from the Registry; no token):
terraform -chdir=modules/linode_volume init
terraform -chdir=modules/linode_volume test

# All modules and composed examples, as CI runs them. bin/test-modules also
# fails a directory with no tests, or whose tests ran none:
bin/test-modules

# Or only the directories named:
bin/test-modules modules/linode_volume examples/dns

# At each directory's oldest supported provider release. --floor comes first,
# and each directory is relative to the repository root, with no "..":
bin/test-modules --floor
bin/test-modules --floor modules/linode_volume

# The same under OpenTofu (tofu init fetches from the OpenTofu registry):
tofu -chdir=modules/linode_volume init
tofu -chdir=modules/linode_volume test
TEST_MODULES_BIN=tofu bin/test-modules
TEST_MODULES_BIN=tofu bin/test-modules --floor
```

Both tools share a directory's `.terraform/` and lock file, so run `init`
again after switching tools; `bin/test-modules` always does.

A plain `init` by hand keeps to the provider release recorded in a
`.terraform.lock.hcl` left by an earlier run; add `-upgrade` to get the newest
one the constraint admits. `bin/test-modules` without `--floor` passes
`-upgrade` itself, so it updates the lock file.

## Shell tests (bats)

The repository's shell gates have bats suites in `tests/shell/`, one per
script, with shared helpers in `tests/helpers/`:

| Suite | Script |
|-------|--------|
| `test_check_protected_twins.bats` | `bin/check-protected-twins` |
| `test_test_modules.bats` | `bin/test-modules` |
| `test_build_docs.bats` | `bin/build-docs` |

Each test builds a scratch git repository in bats' own temporary directory,
so nothing touches the working tree. `terraform` and `terraform-docs` are
stubbed on `PATH`; the protected-twins suite needs GNU diff and the
`en_US.UTF-8` locale. CI's `checks` job runs them, after checking that each
`bin/` script has a suite and that each suite holds at least one test:

```sh
bats tests/shell/test_*.bats
```

## Safety

- **Mock provider only.** Runs plan, or apply against the mock, which
  creates nothing. No real resources, no cost, no credentials.
- This library never targets live infrastructure; the consuming root
  configuration guards that.

## Coverage policy

Cover the valid path **and** a failing case per validation; add a regression
test with each bug fix. A module found missing a validation is tracked as a
GitHub issue on this repository.
