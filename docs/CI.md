# Continuous integration

CI is one GitHub Actions workflow, `.github/workflows/ci.yml`. It runs on
every pull request, on every push to `master`, and once a week on `master`
(scheduled for Monday 06:17 UTC, though GitHub may start it hours later), so
that a new Terraform or `linode/linode` release that breaks the tests shows up
without a pull request. Its `checks`, `terraform` and `opentofu` jobs are all
required checks on `master`. No job needs a Linode token: nothing here creates
real infrastructure.

A newer push to a pull request cancels the run still going on an older one.
A run on `master`, from a push or the weekly schedule, is not cancelled once
it has started; one still waiting behind it can be replaced by a newer run.
Each job stops after 15 minutes. A timeout usually means a step hung, most
often on the network; the log shows which one was running.

Every job runs on a named runner image, `ubuntu-26.04`, which is bumped by
hand in `ci.yml`. The pinned `actionlint` does not know that label yet, so
`.github/actionlint.yaml` lists it; a later image may need the same.

## The `checks` job

Installs Terraform, Python, terraform-docs (verified against a pinned
SHA-256) and pre-commit, then runs every hook in `.pre-commit-config.yaml`
over the whole tree. pre-commit and its dependencies are pinned in
`.github/pre-commit/requirements.txt`, and each is verified against the hashes
there. `no-commit-to-branch` is skipped in CI: it guards a local edit, and the
commit already exists.

| Hook | Checks | A failure means |
|------|--------|-----------------|
| `check-merge-conflict` | conflict markers | a merge was left unresolved |
| `check-added-large-files` | file size | a large file was committed |
| `check-case-conflict` | file names | two names differ only in case |
| `check-yaml` | YAML syntax | a YAML file does not parse |
| `detect-private-key` | private key headers | a key was committed |
| `check-shebang-scripts-are-executable` | scripts in `bin/` | a script has a shebang but is not executable, so `shellcheck` would skip it: `chmod +x` it and stage it |
| `check-executables-have-shebangs` | executable files in `bin/` | an executable file has no shebang, so `shellcheck` would skip it: add the shebang, or `chmod -x` the file if it is not a script, and stage it |
| `gitleaks` | secrets | a credential was committed |
| `terraform_fmt` | Terraform formatting | run `terraform fmt -recursive` |
| `trivy-config-terraform` | Terraform misconfiguration | a module allows an unsafe setting |
| `tflint` | Terraform lint (`.tflint.hcl`) | deprecated syntax, an untyped or undocumented variable, and the like |
| `shellcheck` | shell in `bin/`, the bats suites and `tests/helpers/` | a likely shell bug or an unquoted expansion: fix the line, or add `# shellcheck disable=SCnnnn` with a reason |
| `terraform-docs-check` | module READMEs | a README is stale, or `terraform-docs` is not the pinned version: run `bin/build-docs` with the version `ci.yml` pins |
| `protected-twins-check` | each `_protected` twin's `.tf` files, `main.tf` aside, against its original's | a change reached one side only: make it on both, or declare it in `.protected-twins` (`bin/check-protected-twins --help`) |
| `yamllint` | YAML style (`.yamllint`) | a YAML file breaks the style |
| `markdownlint-docker` | Markdown style (`.markdownlintrc`) | a Markdown file breaks the style |
| `actionlint-docker` | syntax, expressions and `run:` shell in every workflow, whichever one changed | a workflow is malformed, or uses a runner label that neither `actionlint` nor `.github/actionlint.yaml` lists |
| `zizmor` | workflow and Dependabot security, offline | a workflow or update rule is unsafe |

`shellcheck` and `actionlint-docker` pull their images from Docker Hub, the
only registry either project publishes to; when a pull fails there, re-run the
failed job.

Locally, pre-commit passes each hook only the files a commit adds or
changes, so a commit that only deletes files under `modules/` does not run
`protected-twins-check`. Likewise, a commit that only deletes
`.github/actionlint.yaml`, or only bumps the `actionlint` pin in
`.pre-commit-config.yaml`, does not run `actionlint-docker`. CI runs every
hook over the whole tree, so it still catches what the local run missed.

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

It runs `bin/test-modules` in two steps. The first uses the newest
`linode/linode` release the constraints admit. The second,
`bin/test-modules --floor`, uses the oldest release each directory's own
constraint admits: `~> 4.7` runs at 4.7.0. The second step runs only when the
first passed, so a **validate** or **test** failure in it usually means the
directory's code needs a newer provider than its constraint says: raise that
directory's floor, or stop using what the older release lacks.

A failure means one of these:

- **fmt** — a `.tf` file is not formatted.
- **init** — the provider could not be downloaded, or a constraint cannot be
  met. In the floor step it usually means the directory loads a module with a
  higher floor: raise the directory's own floor, or move the composition to
  the top-level `examples/`.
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
- **no floor in its linode constraint** (floor step) — the directory does not
  declare exactly one `linode` constraint of the form `~> X.Y`, so there is no
  release to test. Write it that way, laid out as `terraform fmt` leaves it.
- **resolved linode/linode X, not its floor Y** (floor step) — `init`
  installed a release other than the floor, so the run would not have tested
  the floor. The pin that `bin/test-modules` writes did not take effect; start
  with that script.
- **--floor needs a path relative to the repository root, with no ".."**
  (local runs only) — a directory was named by an absolute path or with
  `..`. CI passes no directory names, so it never fails this way.

## The `opentofu` job

The same loop under OpenTofu, at the exact release `TOFU_VERSION` pins in
`ci.yml` (1.13.14), installed by `opentofu/setup-opentofu` and checked
against the pinned `TOFU_SHA256`. It checks formatting with
`tofu fmt -check -recursive`, which also reads the `.tofutest.hcl` files
`terraform fmt` skips, then runs `TEST_MODULES_BIN=tofu bin/test-modules`
and, as a second step, the same command with `--floor`. Its failures read as
the `terraform` job's do, with `tofu` in place of `terraform`; `init` fetches
the provider from the OpenTofu registry instead.

Its teardown of the two protected modules' apply-based tests prints
`Resource instance cannot be destroyed` and leaves an `errored_test.tfstate`
behind: OpenTofu's cleanup honours `prevent_destroy`, where Terraform's does
not ([`.claude/TESTS.md`](../.claude/TESTS.md)). OpenTofu 1.13 reports this
without failing the run, and `bin/test-modules` lets it pass in those two
directories only. The comment beside `TOFU_VERSION` says why a bump to 1.14
needs that handled first.

## Dependabot

`.github/dependabot.yml` bumps the Actions, the pre-commit hook revisions,
pre-commit itself and the `linode/linode` provider constraint weekly, each
after a seven-day cooldown. The comment at the top of that file lists the pins
it does not reach, which are bumped by hand.

The pre-commit release is named in `.github/pre-commit/requirements.in`.
`requirements.txt` beside it is compiled from that file and lists every
dependency with its hashes, so never edit it directly. To bump pre-commit by
hand, edit `requirements.in`, then recompile from that directory, under the
Python version `ci.yml` gives `setup-python`:

```sh
cd .github/pre-commit
python3.12 -m venv /tmp/pip-tools
/tmp/pip-tools/bin/pip install 'pip-tools>=7.6.2'
/tmp/pip-tools/bin/pip-compile --generate-hashes --strip-extras requirements.in
```

A recompile, by hand or by Dependabot, keeps each dependency at its pinned
release unless pre-commit needs a newer one. When recompiling by hand, add
`--upgrade` to move every dependency to its newest release. After changing the
Python version in `ci.yml`, recompile under the new one: Dependabot takes its
Python version from the header of `requirements.txt`.

The section below is generated by a tool outside this repository; change
the workflow, and the maintainer regenerates it. Lines inside it are long, so
line length is not checked there.

<!-- markdownlint-capture -->
<!-- markdownlint-disable MD013 -->
<!-- BEGIN GENERATED CI DESCRIPTION -->

This section is generated from the workflow files in `.github/workflows/`. Put your own text outside the two marker lines, where it is kept as written: an edit between them stops this section from being updated. Each workflow's file digest below goes out of date with any change to that file, including a change to a step this section does not describe.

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

File digest: `sha256:dba31d20b12a85d5`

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

<!-- END GENERATED CI DESCRIPTION sha256:6dcb066f1ab2a667 -->
<!-- markdownlint-restore -->
