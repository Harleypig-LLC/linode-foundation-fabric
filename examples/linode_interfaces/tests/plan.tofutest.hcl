# OpenTofu twin of plan.tftest.hcl. OpenTofu reads this file in place of that
# one, and Terraform reads only that one. They cannot share a file: Terraform
# needs override_during = plan to see mock values at plan time, and OpenTofu
# refuses the argument and fills them at plan anyway. Comments aside, nothing
# else differs, which bin/test-modules checks. Change both files together.

# Plans the composed Linode Interfaces example under a mock provider: no
# token, no real infrastructure. Run:
# tofu -chdir=examples/linode_interfaces test

mock_provider "linode" {
}

# The whole shape together: firewall, image-less instance on Linode
# Interfaces, a public interface carrying the firewall, a boot disk, and a
# GRUB 2 profile with no helpers block.
run "example_linode_interfaces_plans" {
  command = plan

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

  assert {
    condition     = module.boot_config.kernel == "linode/grub2"
    error_message = "the config profile should boot the GRUB 2 kernel"
  }

  # 1001 is the firewall's mocked id above.
  assert {
    condition     = module.public_interface.firewall_id == 1001
    error_message = "the public interface should be created with the firewall attached"
  }
}
