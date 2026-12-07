# Basic usage of the linode_object_storage_bucket module. This example
# doubles as a plan-only test fixture: tests/validations.tftest.hcl plans it
# under a mock provider to prove the documented usage stays valid.

terraform {
  required_version = ">= 1.11"
}

module "object_storage_bucket" {
  source = "../.."

  region = "us-east-1"
  label  = "harleypig-terraform-state"
}
