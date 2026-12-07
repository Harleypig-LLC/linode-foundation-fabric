# Basic usage of the linode_firewall_device module. This example doubles as a
# plan-only test fixture: tests/validations.tftest.hcl plans it under a mock
# provider to prove the documented usage stays valid.

terraform {
  required_version = ">= 1.11"
}

module "firewall_device" {
  source = "../.."

  firewall_id = 123456
  entity_id   = 654321
}
