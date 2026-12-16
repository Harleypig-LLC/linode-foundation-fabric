# Continuous integration

CI is one GitHub Actions workflow, `.github/workflows/ci.yml`. It runs on
every pull request, on every push to `master`, and once a week on `master`
(Monday 06:17 UTC), so that a new Terraform or `linode/linode` release that
breaks the tests shows up without a pull request. Its `checks`, `terraform`
and `opentofu` jobs are all required checks on `master`. No job needs a
Linode token: nothing here creates real infrastructure.

A newer push to a pull request cancels the run still going on an older one.
A run on `master`, from a push or the weekly schedule, is not cancelled once
it has started; one still waiting behind it can be replaced by a newer run.
Each job stops after 15 minutes; a normal run takes under two, so a timeout
means a step hung, usually on the network.

## The `checks` job

Installs Terraform, Python, terraform-docs (verified against a pinned
SHA-256) and a pinned pre-commit, then runs every hook in
`.pre-commit-config.yaml` over the whole tree. `no-commit-to-branch` is
skipped in CI: it guards a local edit, and the commit already exists.

| Hook | Checks | A failure means |
|------|--------|-----------------|
| `check-merge-conflict` | conflict markers | a merge was left unresolved |
| `check-added-large-files` | file size | a large file was committed |
| `check-case-conflict` | file names | two names differ only in case |
| `check-yaml` | YAML syntax | a YAML file does not parse |
| `detect-private-key` | private key headers | a key was committed |
| `gitleaks` | secrets | a credential was committed |
| `terraform_fmt` | Terraform formatting | run `terraform fmt -recursive` |
| `trivy-config-terraform` | Terraform misconfiguration | a module allows an unsafe setting |
| `tflint` | Terraform lint (`.tflint.hcl`) | deprecated syntax, an untyped or undocumented variable, and the like |
| `terraform-docs-check` | module READMEs | a README is stale, or `terraform-docs` is not the pinned version: run `bin/build-docs` with the version `ci.yml` pins |
| `protected-twins-check` | each `_protected` twin's `.tf` files, `main.tf` aside, against its original's | a change reached one side only: make it on both, or declare it in `.protected-twins` (`bin/check-protected-twins --help`) |
| `yamllint` | YAML style (`.yamllint`) | a YAML file breaks the style |
| `markdownlint-docker` | Markdown style (`.markdownlintrc`) | a Markdown file breaks the style |
| `actionlint-docker` | workflow syntax, expressions and `run:` shell | a workflow is malformed |
| `zizmor` | workflow and Dependabot security, offline | a workflow or update rule is unsafe |

`actionlint-docker` pulls its image from Docker Hub, the only registry its
project publishes to; when a pull fails there, re-run the failed job.

Locally, pre-commit passes each hook only the files a commit adds or
changes, so a commit that only deletes files under `modules/` does not run
`protected-twins-check`. CI runs every hook over the whole tree, so it still
catches the drift.

After the hooks, the job runs the shell tests: the bats suites in
`tests/shell/` (`.claude/TESTS.md`). bats passes a suite that has lost its
tests, so the step first fails if a `bin/` script has no suite, or if a
suite holds no test.

Run the same gate locally with:

```sh
pre-commit run --config .pre-commit-config-fix.yaml --all-files  # fixers
SKIP=no-commit-to-branch pre-commit run --all-files               # checks
```

## The `terraform` job

Checks formatting with `terraform fmt -check -recursive`, then runs
`bin/test-modules`, which runs `terraform init`, `terraform validate` and
`terraform test` in each directory under `modules/` and `examples/`. The
tests run under a mock provider, mostly as plans;
[`.claude/TESTS.md`](../.claude/TESTS.md) describes them.

A failure means one of these:

- **fmt** — a `.tf` file is not formatted.
- **init** — the provider could not be downloaded, or a constraint cannot be
  met.
- **validate** — a module does not parse or does not match the provider
  schema.
- **test** — a run block failed: a plan errored, an assertion did not hold,
  or an `expect_failures` validation did not fire.
- **has no tests/\*.tftest.hcl** or **ran no tests** — a directory has no
  test file, or its tests ran nothing. `terraform test` itself passes on
  zero tests, so `bin/test-modules` refuses such a directory.
- **has no NAME.tftest.hcl beside it** or **differs from NAME.tftest.hcl
  beyond what a twin may** — an OpenTofu twin (`NAME.tofutest.hcl`) has lost
  its Terraform file, or the two have drifted
  ([`.claude/TESTS.md`](../.claude/TESTS.md) says what a twin may differ
  by). Change both.
- **teardown failed** — the test command passed, but destroying what a run
  applied against the mock failed.

## The `opentofu` job

The same loop under OpenTofu, at the exact release `TOFU_VERSION` pins in
`ci.yml` (1.13.11), installed by `opentofu/setup-opentofu` and checked
against the pinned `TOFU_SHA256`. It checks formatting with
`tofu fmt -check -recursive`, which also reads the `.tofutest.hcl` files
`terraform fmt` skips, then runs `TEST_MODULES_BIN=tofu bin/test-modules`.
Its failures read as the `terraform` job's do, with `tofu` in place of
`terraform`; `init` fetches the provider from the OpenTofu registry
instead.

Its teardown of the two protected modules' apply-based tests prints
`Resource instance cannot be destroyed` and leaves an `errored_test.tfstate`
behind: OpenTofu's cleanup honours `prevent_destroy`, where Terraform's does
not ([`.claude/TESTS.md`](../.claude/TESTS.md)). OpenTofu 1.13 reports this
without failing the run, and `bin/test-modules` lets it pass in those two
directories only. The comment beside `TOFU_VERSION` says why a bump to 1.14
needs that handled first.

## Dependabot

`.github/dependabot.yml` bumps the Actions, the pre-commit hook revisions and
the `linode/linode` provider constraint weekly, each after a seven-day
cooldown. The comment at the top of that file lists the pins it does not
reach, which are bumped by hand.

The section below is generated by a tool outside this repository; change
the workflow, and the maintainer regenerates it. Lines inside it are long, so
line length is not checked there.

<!-- markdownlint-capture -->
<!-- markdownlint-disable MD013 -->
<!-- BEGIN GENERATED CI DESCRIPTION -->

This section is generated from the workflow files in `.github/workflows/`. Do not edit between the two marker lines: a change here is refused the next time it is regenerated. Anything outside the markers is kept as written.

## What CI does

- When a pull request is opened, updated with new commits or reopened →
  - the "CI / checks" check runs — Installs terraform-docs, checking it against its published checksum, and pre-commit, and runs every pre-commit check over the whole repository; then checks that each script in bin/ has a bats suite holding at least one test, and runs the shell tests.
  - the "CI / terraform" check runs — Checks the formatting of the modules and examples with terraform fmt, then validates and tests each module and composed example under the newest Terraform 1.x, against a mock provider that needs no credentials.
  - the "CI / opentofu" check runs — Runs the same formatting check, validation and tests as the terraform job, under the pinned OpenTofu release, checked against its published checksum.
- When commits are pushed to `master` →
  - the "CI / checks" check runs — Installs terraform-docs, checking it against its published checksum, and pre-commit, and runs every pre-commit check over the whole repository; then checks that each script in bin/ has a bats suite holding at least one test, and runs the shell tests.
  - the "CI / terraform" check runs — Checks the formatting of the modules and examples with terraform fmt, then validates and tests each module and composed example under the newest Terraform 1.x, against a mock provider that needs no credentials.
  - the "CI / opentofu" check runs — Runs the same formatting check, validation and tests as the terraform job, under the pinned OpenTofu release, checked against its published checksum.
- On a schedule, every Monday, at 06:17 UTC (`17 6 * * 1`) →
  - the "CI / checks" check runs — Installs terraform-docs, checking it against its published checksum, and pre-commit, and runs every pre-commit check over the whole repository; then checks that each script in bin/ has a bats suite holding at least one test, and runs the shell tests.
  - the "CI / terraform" check runs — Checks the formatting of the modules and examples with terraform fmt, then validates and tests each module and composed example under the newest Terraform 1.x, against a mock provider that needs no credentials.
  - the "CI / opentofu" check runs — Runs the same formatting check, validation and tests as the terraform job, under the pinned OpenTofu release, checked against its published checksum.

## Details

### CI (`ci.yml`)

Runs on:

- `pull_request`
- `push`
  - Branches: `master`
- `schedule`
  - every Monday, at 06:17 UTC (`17 6 * * 1`)

#### checks (`checks`)

- What it does: Installs terraform-docs, checking it against its published checksum, and pre-commit, and runs every pre-commit check over the whole repository; then checks that each script in bin/ has a bats suite holding at least one test, and runs the shell tests.

#### terraform (`terraform`)

- What it does: Checks the formatting of the modules and examples with terraform fmt, then validates and tests each module and composed example under the newest Terraform 1.x, against a mock provider that needs no credentials.

#### opentofu (`opentofu`)

- What it does: Runs the same formatting check, validation and tests as the terraform job, under the pinned OpenTofu release, checked against its published checksum.

<!-- END GENERATED CI DESCRIPTION sha256:46f76a47dd6c8206 -->
<!-- markdownlint-restore -->
