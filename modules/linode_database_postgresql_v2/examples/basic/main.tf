# Basic usage of the linode_database_postgresql_v2 module. This example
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

module "database_postgresql_v2" {
  source = "../.."

  engine_id = "postgresql/16"
  label     = "example-pg-db"
  region    = "us-east"
  type      = "g6-nanode-1"
}
