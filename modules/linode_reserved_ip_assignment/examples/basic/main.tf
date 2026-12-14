# Basic usage of the linode_reserved_ip_assignment module. This example
# doubles as a plan-only test fixture: tests/validations.tftest.hcl plans it
# under a mock provider to prove the documented usage stays valid.

terraform {
  required_version = ">= 1.11"

  required_providers {
    linode = {
      source  = "linode/linode"
      version = "~> 4.10"
    }
  }
}

module "reserved_ip_assignment" {
  source = "../.."

  address   = "192.0.2.10"
  linode_id = 123456
}
