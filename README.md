# linode-foundation-fabric

Reusable, single-resource Terraform modules for [Linode][ln] — a "foundation
fabric" (Cloud Foundation Fabric-style) library built on the published
[`linode/linode`][prov] provider. Each module wraps one Linode resource with
validated inputs and credential-free tests against a mock provider.

This library is **generic and reusable**; it holds no account-specific
configuration. It is consumed by git ref (`?ref=vX.Y.Z`) from a root
configuration that manages the live account.

The modules are a **foundation**, not a finished design. Each one works on its
own, but they are meant to be composed and extended into what your own
configuration needs. Two worked examples show how:

- [`examples/dns`](examples/dns) composes `linode_domain`,
  `linode_domain_record` and `linode_rdns` from one `locals` block into a zone
  with its records and reverse DNS.
- [`examples/linode_interfaces`](examples/linode_interfaces) composes
  `linode_instance`, `linode_firewall`, `linode_interface`,
  `linode_instance_disk` and `linode_instance_config` into a server on Linode
  Interfaces with a firewall and a GRUB 2 profile.

Each module's own `examples/` directory shows that module alone.

## Modules

Each module under `modules/` wraps the Linode resource of the same name:

| Module | Wraps |
|--------|-------|
| `linode_account_settings` | `linode_account_settings` |
| `linode_database_access_controls` | `linode_database_access_controls` |
| `linode_database_mysql_v2` | `linode_database_mysql_v2` |
| `linode_database_postgresql_v2` | `linode_database_postgresql_v2` |
| `linode_domain` | `linode_domain` |
| `linode_domain_record` | `linode_domain_record` |
| `linode_firewall` | `linode_firewall` |
| `linode_firewall_device` | `linode_firewall_device` |
| `linode_firewall_settings` | `linode_firewall_settings` |
| `linode_iam_user` | `linode_iam_user` |
| `linode_image` | `linode_image` |
| `linode_instance` | `linode_instance` |
| `linode_instance_protected` | `linode_instance` (delete-protected; create-time attributes ignored) |
| `linode_instance_config` | `linode_instance_config` |
| `linode_instance_disk` | `linode_instance_disk` |
| `linode_instance_disk_protected` | `linode_instance_disk` (delete-protected; deploy-time attributes ignored) |
| `linode_instance_ip` | `linode_instance_ip` |
| `linode_instance_shared_ips` | `linode_instance_shared_ips` |
| `linode_interface` | `linode_interface` |
| `linode_ipv6_range` | `linode_ipv6_range` |
| `linode_lke_cluster` | `linode_lke_cluster` |
| `linode_lke_node_pool` | `linode_lke_node_pool` |
| `linode_lock` | `linode_lock` (early access — beta API) |
| `linode_monitor_alert_definition` | `linode_monitor_alert_definition` |
| `linode_networking_ip` | `linode_networking_ip` |
| `linode_networking_ip_assignment` | `linode_networking_ip_assignment` |
| `linode_nodebalancer` | `linode_nodebalancer` |
| `linode_nodebalancer_config` | `linode_nodebalancer_config` |
| `linode_nodebalancer_node` | `linode_nodebalancer_node` |
| `linode_object_storage_bucket` | `linode_object_storage_bucket` |
| `linode_object_storage_key` | `linode_object_storage_key` |
| `linode_placement_group` | `linode_placement_group` |
| `linode_placement_group_assignment` | `linode_placement_group_assignment` |
| `linode_rdns` | `linode_rdns` |
| `linode_reserved_ip` | `linode_reserved_ip` |
| `linode_reserved_ip_protected` | `linode_reserved_ip` (delete-protected) |
| `linode_reserved_ip_assignment` | `linode_reserved_ip_assignment` |
| `linode_sshkey` | `linode_sshkey` |
| `linode_stackscript` | `linode_stackscript` |
| `linode_token` | `linode_token` |
| `linode_user` | `linode_user` |
| `linode_volume` | `linode_volume` |
| `linode_volume_protected` | `linode_volume` (delete-protected) |
| `linode_vpc` | `linode_vpc` |
| `linode_vpc_subnet` | `linode_vpc_subnet` |

## Usage

```hcl
module "data_volume" {
  source = "github.com/Harleypig-LLC/linode-foundation-fabric//modules/linode_volume?ref=v3.4.0"

  label  = "data"
  region = "us-east"
  size   = 20
}
```

## Requirements

- **Terraform >= 1.11**, or **OpenTofu**. The `required_version`
  constraint admits OpenTofu >= 1.11; 1.13.11 is the release tested. CI runs
  the newest Terraform 1.x and OpenTofu 1.13.11.
- The **`linode/linode`** provider, **4.10 or later in 4.x** (`~> 4.10`), for
  most modules. It is published on both the Terraform and the OpenTofu
  registries, so no special setup is needed; `init` fetches it.

These modules also accept older releases, from 4.7.0 (`~> 4.7`):

- `linode_instance` and `linode_instance_protected`
- `linode_reserved_ip` and `linode_reserved_ip_protected`
- `linode_volume` and `linode_volume_protected`

All the modules in a configuration share one provider release, so a
configuration that also uses any module outside that list needs 4.10 or later.

CI tests every module at the oldest release it accepts and at the newest 4.x.
Those tests check the provider's schema and mocked plans, not how a release
behaves against the live API. If you need a module on an older release than it
accepts, [open an issue][issues].

## Development

Modules are plan-tested with the native test framework Terraform and
OpenTofu share, credential-free (`mock_provider`, mostly `command = plan`;
nothing real is created). `init`
fetches the provider schema from the registry (no Linode token):

```sh
terraform -chdir=modules/linode_volume init
terraform -chdir=modules/linode_volume test

tofu -chdir=modules/linode_volume init
tofu -chdir=modules/linode_volume test
```

`bin/test-modules` runs every module and example under Terraform, or under
OpenTofu with `TEST_MODULES_BIN=tofu`. It uses the newest provider release;
`bin/test-modules --floor` uses the oldest one each module accepts.

See [`.claude/TESTS.md`](.claude/TESTS.md). What CI checks, and what each
failure means, is in [`docs/CI.md`](docs/CI.md).

[issues]: https://github.com/Harleypig-LLC/linode-foundation-fabric/issues
[ln]: https://www.linode.com
[prov]: https://registry.terraform.io/providers/linode/linode/latest
