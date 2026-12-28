# linode-foundation-fabric Conventions

Repo-specific conventions. The maintainer's general agent guidance, which
lives outside this repository, carries everything generic — git/gh workflow,
code style, the QA *dimensions*, Terraform conventions. This file records only
what is specific to **this** repo and overrides that guidance where they
differ.

linode-foundation-fabric is a **generic, reusable** Terraform module library
(Cloud Foundation Fabric-style) for Linode, built on the published
[`linode/linode`](https://registry.terraform.io/providers/linode/linode/latest)
provider. It holds **no account-specific configuration** — that lives in the
consuming root configuration. One clean, validated, tested module per Linode
resource.

## Relationship to consumers

- A root configuration **consumes** this library by pinned git ref
  (`?ref=vX.Y.Z`): its configs `source` these modules and bump the ref to
  adopt a new release.
- **The provider is Linode's own** (`linode/linode` on the Registry, built
  from `linode/terraform-provider-linode`). This library has no provider
  repository of its own.

## Module layout

One module per Linode resource, `modules/<resource>/`:

```text
modules/linode_<resource>/
  main.tf         # the resource (see the two interface shapes below)
  variables.tf    # inputs + validation blocks (become the test failure cases)
  outputs.tf      # computed results (scalars, or maps keyed by the input key)
  provider.tf     # required_version + required_providers (linode) — self-contained
  README.md       # terraform-docs-generated tables + hand-written prose
  tests/*.tftest.hcl  # native tests against a mock provider
```

**Two interface shapes — chosen by the resource, not for uniformity.** A
module uses whichever fits how its resource is actually declared and composed;
mixing the two across the library is deliberate, not drift. The two bullets
below say when each one fits.

- **Factory** (`linode_domain`, `linode_domain_record`, `linode_rdns`) — the
  module takes a `map(object({...}))` and `for_each`es the resource
  internally, so one module instance manages many; outputs are maps keyed by
  the input key. Right for **bulk-collection** resources (a zone's records)
  with no cross-module interdependency. The caller passes the whole map and
  does **not** `for_each` the module.
- **Single-resource** (everything else — `linode_instance`, `linode_volume`,
  `linode_firewall`, …) — the module manages **one** resource with scalar/list
  inputs (lists being that resource's own sub-blocks: rules, devices, tags)
  and **scalar outputs**. The **caller** composes with its own `for_each`
  (`module.servers["web"].instance_id`) and cross-references the scalar
  outputs between calls. Preferred when the resource has rich
  interdependencies or is composed with sibling resources.

**Each module carries its own `provider.tf`** (a copy of the root
`provider.tf` template: `required_version` + the `linode` provider constraint,
which may be lower than the template's), so a module stays self-contained when
sourced by ref. `README.md.template` is the scaffold for a new module.

**Each module sets its own provider floor.** Its constraint, `~> X.Y`, names
the oldest `linode/linode` release the module is known to work with, and CI
tests that release beside the newest. The default, in the `provider.tf`
template, is `~> 4.10`; `git grep -n '"~> 4' -- 'modules/*/provider.tf'`
shows what each module declares. Nobody searches for a module's true minimum
in advance: a floor moves down when someone who needs an older release opens
an issue and the module passes at that release.

To lower a module's floor:

1. Change the constraint in its `provider.tf` and in its own `examples/`.
2. If it has a `_protected` twin, or is one, change the other side to match;
   `protected-twins-check` compares them.
3. Check that every other module loaded by its tests also admits the lower
   release. A composition that needs a module with a higher floor belongs in
   the top-level `examples/`, with its own constraint and tests.
4. In each changed module's README and code comments, find every statement
   that cites the provider's source or behaviour at a named release
   (`git grep -nE '(^|[^0-9.])v?4\.[0-9]' -- modules/` lists the candidates,
   the provider constraints among them). Re-read the provider's source at the
   new floor release. Correct each statement that does not hold there, and
   update the releases named in every one. Leave a dated record of a test run
   as it is.
5. Run `bin/build-docs`, then `bin/test-modules --floor` on each changed
   module, under both tools (`TESTS.md`).
6. Update the list of lower floors in `README.md` *Requirements*.

**Every constraint stops at 5.0, on purpose.** The modules are tested against
4.x only, and a major provider release may change the resources they wrap.
The cap moves to 5.x in the change that tests the modules against it. On
2026-12-15 the newest `linode/linode` was 4.11.0, and no 5.x release date was
known. When 5.0 ships, expect Dependabot to propose `~> 5.0` for every
module, including those with a lower floor. Merging that would drop 4.x
support everywhere, so do not merge it just because CI is green: first test
the modules against 5.x and choose the new floors.

## Toolchain — real Terraform + the Registry provider

Uses a **locally installed `terraform`** (CI uses `setup-terraform`). The
`linode/linode` provider is **published**, so `terraform init` fetches it from
the Registry — **no dev-override**. Tests run against `mock_provider`
(mostly plans; two files also apply against the mock), so `init` needs no
Linode credentials (it only downloads the provider schema).

**OpenTofu is supported too.** Every module and example runs under `tofu`
(the `required_version` constraint admits OpenTofu >= 1.11; 1.13.14, pinned
in CI as `TOFU_VERSION`, is the release tested), and `tofu init` fetches
`linode/linode` from the OpenTofu registry. The modules use no feature only
one tool has, and gain none: a module stays plain HCL both tools accept. The
two tools share each directory's `.terraform/` and lock file, so run `init`
again after switching tools (`bin/test-modules` always does).

- **tflint** (`.tflint.hcl`, bundled terraform ruleset, recommended preset; no
  `--init`/`--deep`) — credential-free.
- **trivy config** (terraform misconfig scanner).
- **shellcheck** lints the shell in `bin/`, the bats suites and their helpers
  (`pre-commit run shellcheck --all-files`). A `bin/` script must be
  executable and have a shebang, or `shellcheck` skips it.
  `check-shebang-scripts-are-executable` refuses a script with a shebang that
  is not executable, and `check-executables-have-shebangs` refuses an
  executable file with no shebang.
- **terraform-docs** generates each module's README via `bin/build-docs`
  (config: `.terraform-docs.yml`), the single code path for both the
  regenerate hook and the `terraform-docs-check` gate (`bin/build-docs
  --check`), so they cannot drift. A module keeps hand-written prose around
  the generated block. `bin/build-docs` refuses any `terraform-docs` but the
  version CI pins (`TERRAFORM_DOCS_VERSION` in `.github/workflows/ci.yml`),
  since another version renders every README differently.

## Versioning & tagging

**One `vX.Y.Z` tag stream covers the whole repository.** Every module shares
the one version; nothing is tagged per module. A `v0.y.z` release may break
anything. From `v1.0.0` on the library is stable, so a breaking
change to any module's interface (an input or output removed, renamed or
retyped) takes a major bump. Tags are annotated and cut at the merge commit
on `master`. **Pushing a tag triggers no workflow:** `ci.yml` has no tag
trigger, and a release is the tag alone. A consumer pins a module by
`?ref=vX.Y.Z`.

The usage examples (`README.md`, `examples/`, the module READMEs) name the
release about to be cut, not the newest existing tag. They are bumped in the
last pull request before a tag, so between that merge and the tag they name
a ref that does not exist yet. `git grep -n 'ref=v[0-9]'` lists them.

## Team-managed delegation

`team-managed: enabled` — substantive edits (module code, docs, tests,
`.claude/` rules) route through the appropriate role-subagent rather than
the orchestrator editing directly. It is an advisory nudge only; nothing
blocks a direct edit.

## Merge policy

`master` is PR-only. Branch first; never commit on `master`. The local
`no-commit-to-branch` hook plus a server-side ruleset enforce it. The
required checks are CI's `checks`, `terraform` and `opentofu` jobs, described
in `docs/CI.md`.

## Quality assurance

Mapped to the QA dimensions of the maintainer's general agent guidance.
**Status:** Active · Planned · Off · N/A · Missing (applies, nothing checks
it, and nothing has been decided). A QA pass here includes the Terraform
review: fmt, validate, tflint, trivy, the native tests and README currency.

| # | Dimension | Status | Notes |
|---|-----------|--------|-------|
| 1 | Format | **Active** | `terraform fmt` (gated: pre-commit + CI). |
| 2 | Lint | **Active** | `tflint --recursive` (bundled ruleset, recommended preset) for the modules and `shellcheck` for the shell scripts and bats suites, both gated in pre-commit + CI. |
| 3 | Type-check | **N/A** | HCL. |
| 4 | Code smell | **Off** | No smell or complexity tool runs or gates a change, though tflint's recommended preset catches a few smells (unused declarations, deprecated syntax); module structure is reviewed by hand when asked for. |
| 5 | Security | **Active** | `trivy config` (terraform misconfig) gated. Secrets: `gitleaks` + `detect-private-key` Active. Audit trail: **N/A**. The library takes no action of its own; it holds no credentials and runs only against a mock, so nothing it does needs recording or attributing. Changes applied with its modules are recorded by the consuming root configuration and the Linode account. |
| 6 | Tests | **Active** | Mock-provider `.tftest.hcl` per module (`mock_provider`, credential-free), run by `bin/test-modules` under Terraform and OpenTofu, at the newest provider release and at each module's floor; bats suites for the `bin/` scripts. See `TESTS.md`. |
| 7 | UI/UX | **N/A** | No UI. |
| 8 | End-to-end | **N/A** | The consuming root configuration owns real-infra testing. |
| 9 | Compatibility | **Active** | Two tools: Terraform (newest 1.x) and OpenTofu (pinned 1.13.14), each a CI job. One provider, at two releases in each job: the newest 4.x and each module's floor (`bin/test-modules --floor`). |
| 10 | Performance | **N/A** | Config repo. |
| 11 | Reliability | **N/A** | No runtime. |
| 12 | Build | **Active** | `terraform validate` and `tofu validate` per module (CI, provider from each tool's registry). |
| 13 | Documentation | **Active** | terraform-docs READMEs via `bin/build-docs`, gated by `terraform-docs-check`. |
| 14 | Code review | **Active** (informal) | PR required; solo self-merge, with an automated review pass on each diff. |
| 15 | CI | **Active** | GitHub Actions, on every pull request, every push to `master`, and weekly on `master` (scheduled for Monday 06:17 UTC, though GitHub may start it hours later) to catch an upstream Terraform or provider release that breaks the tests; `docs/CI.md` describes the jobs, all of which are required checks. |
| 16 | Safety | **N/A** | The library itself cannot cause harm: it moves no money, controls no device, and creates, changes or deletes nothing — its tests plan, or apply against a mock. A module's resources can be destroyed only when a consuming root configuration applies it, so that hazard is the consumer's to gate; the `_protected` twins give a caller `prevent_destroy` where it wants one. |
