# OpenTofu twin of outputs.tftest.hcl. OpenTofu reads this file in place of
# that one, and Terraform reads only that one. The two cannot share a file:
# Terraform needs override_during = plan to see mock values at plan time,
# and OpenTofu refuses the argument, filling them at plan anyway; and where
# a run configures an attribute the mock gives a default, OpenTofu refuses
# the default, so that run here carries an override_resource with no values
# in its place. Nothing else differs. Change both files together: they
# declare the same runs, which bin/test-modules checks.

# Plan-only tests for the module's outputs. command = plan never creates real
# infrastructure; mock_provider satisfies provider config so no Linode token
# is needed. Run: terraform -chdir=modules/linode_instance_protected test
#
# The mock supplies the computed attributes at plan time
# (override_during = plan). The private address sorts before the public one,
# which is the case where taking element 0 of the ipv4 set returned the
# private address.

mock_provider "linode" {

  mock_resource "linode_instance" {
    defaults = {
      ipv4               = ["45.79.10.20", "192.168.130.5"]
      private_ip_address = "192.168.130.5"
      ipv6               = "2600:3c00::f03c:91ff:fe00:1/128"
      has_user_data      = true
    }
  }
}

variables {
  region     = "us-central"
  type       = "g6-standard-1"
  image      = "linode/ubuntu22.04"
  private_ip = true
}

run "ip_address_is_public_when_private_sorts_first" {
  command = plan

  assert {
    condition     = output.instance_ip_address == "45.79.10.20"
    error_message = "instance_ip_address must be the public address, not the private one that sorts first"
  }

  assert {
    condition     = output.instance_private_ip_address == "192.168.130.5"
    error_message = "instance_private_ip_address should pass the private address through"
  }
}

run "ip_address_takes_lowest_of_several_public" {
  command = plan

  override_resource {
    target = linode_instance.instance
    values = {
      ipv4               = ["96.126.100.1", "192.168.128.3", "45.79.10.20"]
      private_ip_address = "192.168.128.3"
    }
  }

  assert {
    condition     = output.instance_ip_address == "45.79.10.20"
    error_message = "with several public addresses, instance_ip_address should be the lowest in lexicographic order"
  }
}

run "ip_address_with_private_ip_off" {
  command = plan

  variables {
    private_ip = false
  }

  override_resource {
    target = linode_instance.instance
    values = {
      ipv4               = ["45.79.10.20"]
      private_ip_address = null
    }
  }

  assert {
    condition     = output.instance_ip_address == "45.79.10.20"
    error_message = "with no private address, instance_ip_address should be the only address"
  }
}

run "ipv6_and_has_user_data_pass_through" {
  command = plan

  assert {
    condition     = output.instance_ipv6 == "2600:3c00::f03c:91ff:fe00:1/128"
    error_message = "instance_ipv6 should pass the provider's ipv6 attribute through"
  }

  assert {
    condition     = output.has_user_data == true
    error_message = "has_user_data should pass the provider's attribute through"
  }
}
