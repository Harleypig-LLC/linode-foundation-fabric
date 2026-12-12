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
```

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
`bin/` script has a suite and that the test count has not fallen below
`MIN_TESTS` in `ci.yml`:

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
