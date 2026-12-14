# Plan-only tests for the linode_instance_disk_protected module. command =
# plan never creates real infrastructure; mock_provider satisfies provider
# config so no Linode token is needed. Run:
# terraform -chdir=modules/linode_instance_disk_protected test

# The id output converts the disk's id to a number. OpenTofu's mock fills a
# computed string with random letters at plan time, which cannot convert;
# Terraform leaves it unknown at plan. A numeric default serves both.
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

run "valid_disk_plans" {
  command = plan

  assert {
    condition     = linode_instance_disk.this.size == 1024
    error_message = "planned disk size should match the input"
  }
}

# The provider ties authorized_keys, authorized_users and stackscript_data to
# image (AlsoRequires), so a swap or raw disk plans only while the module
# leaves all three null.
run "imageless_swap_disk_plans" {
  command = plan

  variables {
    image      = null
    label      = "swap"
    filesystem = "swap"
  }

  assert {
    condition     = linode_instance_disk.this.authorized_keys == null && linode_instance_disk.this.authorized_users == null && linode_instance_disk.this.stackscript_data == null
    error_message = "an image-less disk should pass no image-bound arguments"
  }
}

# Each of the three is RequiresReplace, and a disk created under the old
# behaviour holds [] and {} in state; sending null there would replace it.
run "image_disk_keeps_empty_defaults" {
  command = plan

  assert {
    condition     = try(length(linode_instance_disk.this.authorized_keys) == 0 && length(linode_instance_disk.this.authorized_users) == 0 && length(nonsensitive(linode_instance_disk.this.stackscript_data)) == 0, false)
    error_message = "an image disk should still send the empty defaults its state holds"
  }
}

run "rejects_nonpositive_linode_id" {
  command = plan

  variables {
    linode_id = 0 # must be a positive integer
  }

  expect_failures = [var.linode_id]
}

run "rejects_bad_label" {
  command = plan

  variables {
    label = "bad name!" # spaces and "!" are not allowed
  }

  expect_failures = [var.label]
}

run "rejects_size_zero" {
  command = plan

  variables {
    size = 0 # disk size must be positive
  }

  expect_failures = [var.size]
}

run "rejects_bad_filesystem" {
  command = plan

  variables {
    filesystem = "zfs" # not one of raw, swap, ext3, ext4, initrd
  }

  expect_failures = [var.filesystem]
}

run "rejects_negative_stackscript_id" {
  command = plan

  variables {
    stackscript_id = -1 # must be positive when set
  }

  expect_failures = [var.stackscript_id]
}

run "example_basic_plans" {
  command = plan

  module {
    source = "./examples/basic"
  }
}
