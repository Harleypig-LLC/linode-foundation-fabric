# linode-foundation-fabric Test Layout

The global `testing.md` carries the bar (success + failure paths, a regression
test per bug); this file records what exists here and how to run it.

## Terraform tests: credential-free, plan-only

Every module has `tests/*.tftest.hcl` using Terraform's native `terraform
test` framework, **plan-only** (`command = plan`) with `mock_provider "linode"
{}`. This needs **no Linode credentials** and creates **no real
infrastructure** — it is what gates `master`. Real-infrastructure testing is
the consuming root configuration's job, not this library's.

`terraform init` fetches the `linode/linode` provider schema from the Registry
(no token — a plain provider download). `mock_provider` then supplies
behavior, and `command = plan` never creates resources.

## The same tests under OpenTofu

`tofu test` reads the same `*.tftest.hcl` files, and every module and example
passes under it: CI's `opentofu` job runs them at OpenTofu 1.13.11, beside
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
`NAME.tftest.hcl` (Terraform ignores it). A twin's header says how it
differs; it declares the same runs in the same order, which
`bin/test-modules` checks under both tools. Change a test with a twin in
both files.

OpenTofu cannot tear down the apply-based tests of
`linode_instance_protected` and `linode_instance_disk_protected`: its
cleanup honours `prevent_destroy`, where Terraform's does not, and in
`linode_instance_protected` it also refuses the create run's `ipv4`
override. Each prints an error and leaves an `errored_test.tfstate`
(ignored by git) in the module directory. OpenTofu 1.13 does not fail the
run for it; see the comment beside `TOFU_VERSION` in `ci.yml` before
bumping past 1.13.

## What is tested

Per module: a valid `command = plan` run (asserting the resource plans and key
inputs pass through), plus an `expect_failures` run for **each** input
`validation` block — so every validator has a failing-input regression case.

Per composed example under `examples/`: a `command = plan` run of the whole
composition, so the modules keep fitting together.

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

# The same under OpenTofu (tofu init fetches from the OpenTofu registry):
tofu -chdir=modules/linode_volume init
tofu -chdir=modules/linode_volume test
TEST_MODULES_BIN=tofu bin/test-modules
```

Both tools share a directory's `.terraform/` and lock file, so run `init`
again after switching tools; `bin/test-modules` always does.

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

- **`command = plan` only.** No real resources, no cost, no credentials.
- This library never targets live infrastructure; the consuming root
  configuration guards that.

## Coverage policy

Cover the valid path **and** a failing case per validation; add a regression
test with each bug fix (`testing.md`). A module found missing a validation is
tracked as a GitHub issue on this repository.
