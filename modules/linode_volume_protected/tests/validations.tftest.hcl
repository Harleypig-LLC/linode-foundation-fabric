# Plan-only tests for the linode_volume_protected module (the prevent_destroy
# variant). The input validations mirror ../linode_volume — prevent_destroy
# only affects destroy, which a plan-only create test does not exercise, so
# the assertable behaviour is identical. command = plan never creates real
# infrastructure; mock_provider satisfies provider config so no Linode token
# is needed. Run: terraform -chdir=modules/linode_volume_protected test

mock_provider "linode" {}

variables {
  label  = "test-volume"
  size   = 20
  region = "us-east"
}

run "valid_volume_plans" {
  command = plan

  assert {
    condition     = linode_volume.this.size == 20
    error_message = "planned volume size should match the input"
  }
}

run "rejects_short_label" {
  command = plan

  variables {
    label = "ab" # fewer than 3 characters
  }

  expect_failures = [var.label]
}

run "rejects_label_bad_start" {
  command = plan

  variables {
    label = "-bad" # must start with an alphanumeric character
  }

  expect_failures = [var.label]
}

run "rejects_size_too_small" {
  command = plan

  variables {
    size = 5 # below the 10 GB minimum
  }

  expect_failures = [var.size]
}

run "rejects_size_too_large" {
  command = plan

  variables {
    size = 16385 # above the 16384 GB maximum
  }

  expect_failures = [var.size]
}

run "accepts_the_largest_size" {
  command = plan

  variables {
    size = 16384 # the maximum itself
  }

  assert {
    condition     = linode_volume.this.size == 16384
    error_message = "the largest allowed size should be planned on the volume"
  }
}

run "rejects_invalid_region" {
  command = plan

  variables {
    region = "mars-1" # not a valid Linode region
  }

  expect_failures = [var.region]
}

run "accepts_new_style_region" {
  command = plan

  variables {
    region = "us-mia" # a region id newer than the old allow-list
  }
}

run "accepts_numbered_region" {
  command = plan

  variables {
    region = "jp-tyo-3" # a numbered region id
  }
}

run "encryption_defaults_to_null" {
  command = plan

  assert {
    condition     = var.encryption == null
    error_message = "encryption should default to null, leaving the value to the provider"
  }
}

run "encryption_reaches_the_resource" {
  command = plan

  variables {
    encryption = "disabled"
  }

  assert {
    condition     = linode_volume.this.encryption == "disabled"
    error_message = "the configured encryption should be planned on the volume"
  }
}

run "rejects_invalid_encryption" {
  command = plan

  variables {
    encryption = "on" # only enabled or disabled
  }

  expect_failures = [var.encryption]
}

run "rejects_negative_linode_id" {
  command = plan

  variables {
    linode_id = -1 # must be positive when set
  }

  expect_failures = [var.linode_id]
}

run "rejects_bad_tag" {
  command = plan

  variables {
    tags = ["ok", "a"] # "a" is shorter than the 3-char minimum
  }

  expect_failures = [var.tags]
}

run "rejects_bad_timeout_format" {
  command = plan

  variables {
    timeouts = { create = "5x" } # must be <number>[smh]
  }

  expect_failures = [var.timeouts]
}

run "source_volume_id_reaches_the_resource" {
  command = plan

  variables {
    source_volume_id = 4242
  }

  assert {
    condition     = linode_volume.this.source_volume_id == 4242
    error_message = "source_volume_id should reach the resource"
  }
}

run "rejects_nonpositive_source_volume_id" {
  command = plan

  variables {
    source_volume_id = 0 # not a volume ID
  }

  expect_failures = [var.source_volume_id]
}

run "example_basic_plans" {
  command = plan

  module {
    source = "./examples/basic"
  }
}
