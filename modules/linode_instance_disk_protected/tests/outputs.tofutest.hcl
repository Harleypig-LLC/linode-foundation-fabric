# OpenTofu twin of outputs.tftest.hcl. OpenTofu reads this file in place of
# that one, and Terraform reads only that one. They cannot share a file:
# Terraform needs override_during = plan to see mock values at plan time,
# and OpenTofu refuses the argument and fills them at plan anyway; and
# OpenTofu refuses a mock value for an attribute a run configures, so such
# a run here carries an override_resource with no values instead. Comments
# aside, nothing else differs, which bin/test-modules checks. Change both
# files together.

# Plan-only test for the id output, which a config profile's device disk_id
# consumes. OpenTofu's mock supplies the computed id at plan time, so the
# output's conversion is exercised. Run: tofu
# -chdir=modules/linode_instance_disk_protected test

mock_provider "linode" {

  mock_resource "linode_instance_disk" {
    defaults = {
      id = "789"
    }
  }
}

variables {
  linode_id = 123
  label     = "boot"
  size      = 1024
  image     = "linode/ubuntu22.04"
}

run "id_output_is_numeric" {
  command = plan

  assert {
    condition     = output.id == 789
    error_message = "the id output should be the disk ID as a number"
  }
}
