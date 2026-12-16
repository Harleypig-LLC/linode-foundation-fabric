# linode-foundation-fabric — Agent Guide

Auto-loaded entry point for AI agents working in linode-foundation-fabric — a
generic, reusable Terraform module library (CFF-style) for Linode, built on
the published `linode/linode` provider.

## The few things to internalize first

- **This is a library, not live infra.** It holds no account-specific config.
  Modules are validated and plan-tested here; real infrastructure is exercised
  by the consuming root configuration, never here.
- **One module per Linode resource** (`modules/linode_<resource>/`), in one
  of two interface shapes. A **factory** takes a map, runs `for_each` inside
  the module and returns maps; it suits bulk collections. A
  **single-resource** module takes scalar and list inputs, manages one
  resource and returns scalars; the caller composes it with its own
  `for_each`. See `CONVENTIONS.md`. Inputs mirror settable attributes,
  outputs the computed ones.
- **The provider is published** (`linode/linode` on the Registry), so
  `terraform init` fetches it — no dev-override. Tests are credential-free
  (`mock_provider`, `command = plan`). See `TESTS.md`.
- **`master` is PR-only.** Branch first; never commit on `master`.
- **Consumers pin this by git ref** (`?ref=vX.Y.Z`) and bump the ref to adopt
  a new release.

## Where the rest lives

Repo conventions and the QA picture are in [CONVENTIONS.md](CONVENTIONS.md);
the test layout in [TESTS.md](TESTS.md). Generic agent behavior — git/gh
workflow, code style, Terraform tooling, the QA dimensions — comes from the
maintainer's general agent guidance, which lives outside this repository.
This repository defers to that guidance except where `CONVENTIONS.md`
overrides it.

@CONVENTIONS.md
@TESTS.md
