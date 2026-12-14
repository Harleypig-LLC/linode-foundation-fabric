# OpenTofu twin of outputs.tftest.hcl. OpenTofu reads this file in place of
# that one, and Terraform reads only that one. The two cannot share a file:
# Terraform needs override_during = plan to see mock values at plan time,
# and OpenTofu refuses the argument, filling them at plan anyway; and where
# a run configures an attribute the mock gives a default, OpenTofu refuses
# the default, so that run here carries an override_resource with no values
# in its place. Nothing else differs. Change both files together: they
# declare the same runs, which bin/test-modules checks.

# Plan-only test for the id output, which a config profile's device disk_id
# consumes. The mock supplies the computed id at plan time
# (override_during = plan), so the output's conversion is exercised.
# Run: terraform -chdir=modules/linode_instance_disk_protected test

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
