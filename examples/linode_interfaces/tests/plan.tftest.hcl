# Plans the composed Linode Interfaces example under a mock provider: no
# token, no real infrastructure. Run:
# terraform -chdir=examples/linode_interfaces test

mock_provider "linode" {
  override_during = plan
}

# The whole shape together: firewall, image-less instance on Linode
# Interfaces, a public interface carrying the firewall, a boot disk, and a
# GRUB 2 profile with no helpers block.
run "example_linode_interfaces_plans" {
  command = plan

  # A mocked computed id is a random string, which the numeric ID inputs
  # downstream cannot take, so each id read across modules is numeric here.
  override_resource {
    target          = module.instance.linode_instance.instance
    override_during = plan
    values = {
      id = "2002"
    }
  }

  override_resource {
    target          = module.firewall.linode_firewall.this
    override_during = plan
    values = {
      id = "1001"
    }
  }

  override_resource {
    target          = module.boot_disk.linode_instance_disk.this
    override_during = plan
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
