# OpenTofu twin of interfaces.tftest.hcl. OpenTofu reads this file in place of
# that one, and Terraform reads only that one. They cannot share a file:
# Terraform needs override_during = plan to see mock values at plan time,
# and OpenTofu refuses the argument and fills them at plan anyway; and
# OpenTofu refuses a mock value for an attribute a run configures, so such
# a run here carries an override_resource with no values instead. Comments
# aside, nothing else differs, which bin/test-modules checks. Change both
# files together.

# Plan-only tests for the create-time interface_generation and network_helper
# inputs. command = plan never creates real infrastructure; mock_provider
# satisfies provider config so no Linode token is needed. Run:
# tofu -chdir=modules/linode_instance test
#
# interface_generation is Optional + Computed on the provider side. OpenTofu's
# mock supplies a computed value at plan time, so the planned value tells the
# two paths apart: unset, the provider's value stands (the module sent
# nothing); set, the configured value wins. The mock value is neither API
# value, so a run that sets either one fails if the module drops it.

mock_provider "linode" {

  mock_resource "linode_instance" {
    defaults = {
      interface_generation = "provider_default"
      ipv4                 = ["198.51.100.10"]
    }
  }
}

variables {
  region = "us-central"
  type   = "g6-standard-1"
}

run "interface_generation_unset_leaves_choice_to_account" {
  command = plan

  assert {
    condition     = linode_instance.instance.interface_generation == "provider_default"
    error_message = "with interface_generation unset the module must not send it; the provider-computed value should stand"
  }

  assert {
    condition     = linode_instance.instance.network_helper == null
    error_message = "network_helper should be omitted when unset"
  }
}

# The shape the Linode Interfaces servers are created with: an image-less
# instance (the boot disk and a GRUB 2 config profile are their own
# resources), Network Helper off, and no instance-level firewall_id, which
# the API reserves for legacy configuration profile interfaces.
run "linode_interfaces_instance_plans" {
  command = plan

  variables {
    interface_generation = "linode"
    network_helper       = false
  }

  override_resource {
    target = linode_instance.instance
    values = {}
  }

  assert {
    condition     = linode_instance.instance.interface_generation == "linode"
    error_message = "interface_generation = linode should pass through to the instance"
  }

  assert {
    condition     = linode_instance.instance.network_helper == false
    error_message = "network_helper = false should pass through to the instance"
  }

  assert {
    condition     = linode_instance.instance.firewall_id == null
    error_message = "no instance-level firewall_id should be planned"
  }
}

run "legacy_config_passes_through" {
  command = plan

  variables {
    interface_generation = "legacy_config"
  }

  override_resource {
    target = linode_instance.instance
    values = {}
  }

  assert {
    condition     = linode_instance.instance.interface_generation == "legacy_config"
    error_message = "interface_generation = legacy_config should pass through"
  }
}

run "rejects_unknown_interface_generation" {
  command = plan

  variables {
    interface_generation = "linode_interfaces" # the API value is "linode"
  }

  expect_failures = [var.interface_generation]
}

run "rejects_empty_interface_generation" {
  command = plan

  variables {
    interface_generation = ""
  }

  expect_failures = [var.interface_generation]
}

# The whole shape together: firewall, image-less instance on Linode
# Interfaces, a public interface carrying the firewall, a boot disk, and a
# GRUB 2 profile with no helpers block.
run "example_linode_interfaces_plans" {
  command = plan

  module {
    source = "./examples/linode_interfaces"
  }

  # A mocked computed id is a random string, which the numeric ID inputs
  # downstream cannot take, so each id read across modules is numeric here.
  override_resource {
    target = module.instance.linode_instance.instance
    values = {
      id = "2002"
    }
  }

  override_resource {
    target = module.firewall.linode_firewall.this
    values = {
      id = "1001"
    }
  }

  override_resource {
    target = module.boot_disk.linode_instance_disk.this
    values = {
      id = "3003"
    }
  }
}

# The API reserves the instance's firewall_id for legacy configuration
# profile interfaces; on Linode Interfaces the firewall goes on the
# interface.
run "rejects_firewall_id_on_linode_interfaces" {
  command = plan

  variables {
    interface_generation = "linode"
    firewall_id          = "1001"
  }

  expect_failures = [linode_instance.instance]
}

run "allows_firewall_id_on_legacy_config" {
  command = plan

  variables {
    interface_generation = "legacy_config"
    firewall_id          = "1001"
  }

  override_resource {
    target = linode_instance.instance
    values = {}
  }

  assert {
    condition     = linode_instance.instance.firewall_id == 1001
    error_message = "a legacy-config instance may still take a firewall_id"
  }
}

# The output carries the API's value, not the input, so an instance left to
# the account default still reports which model it runs on.
run "interface_generation_output_reports_computed_value" {
  command = plan

  assert {
    condition     = output.interface_generation == "provider_default"
    error_message = "with the input unset the output should carry the provider's computed value"
  }
}

run "interface_generation_output_reports_configured_value" {
  command = plan

  variables {
    interface_generation = "linode"
  }

  override_resource {
    target = linode_instance.instance
    values = {}
  }

  assert {
    condition     = output.interface_generation == "linode"
    error_message = "the output should carry the configured interface_generation"
  }
}
