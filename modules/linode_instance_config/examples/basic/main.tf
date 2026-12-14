# Basic usage of the linode_instance_config module. This example doubles as a
# plan-only test fixture: tests/validations.tftest.hcl plans it under a mock
# provider to prove the documented usage stays valid.

terraform {
  required_version = ">= 1.11"

  required_providers {
    linode = {
      source  = "linode/linode"
      version = "~> 4.10"
    }
  }
}

module "instance_config" {
  source = "../.."

  linode_id = 123
  label     = "cfg"
}
