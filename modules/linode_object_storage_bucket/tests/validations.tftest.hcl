# Plan-only tests for the linode_object_storage_bucket module. command = plan
# never creates real infrastructure; mock_provider satisfies provider config so
# no Linode token is needed. Run:
# terraform -chdir=modules/linode_object_storage_bucket test

mock_provider "linode" {}

variables {
  region = "us-east-1"
  label  = "harleypig-terraform-state"
}

run "valid_bucket_plans" {
  command = plan

  assert {
    condition     = linode_object_storage_bucket.this.label == "harleypig-terraform-state"
    error_message = "planned bucket label should match the input"
  }
}

run "rejects_bad_region" {
  command = plan

  variables {
    region = "useast1" # missing the hyphen, not a region/cluster id
  }

  expect_failures = [var.region]
}

run "rejects_short_label" {
  command = plan

  variables {
    label = "ab" # fewer than 3 characters
  }

  expect_failures = [var.label]
}

run "rejects_uppercase_label" {
  command = plan

  variables {
    label = "Bad-Bucket" # uppercase not allowed in an S3 bucket name
  }

  expect_failures = [var.label]
}

run "settings_reach_the_resource" {
  command = plan

  variables {
    acl           = "public-read"
    cors_enabled  = true
    endpoint_type = "E3"
    versioning    = true
    lifecycle_rules = [
      {
        id                            = "expire-old"
        enabled                       = true
        prefix                        = "logs/"
        expiration                    = { days = 30 }
        noncurrent_version_expiration = { days = 7 }
      }
    ]
  }

  assert {
    condition     = linode_object_storage_bucket.this.acl == "public-read"
    error_message = "acl should reach the resource"
  }

  assert {
    condition     = linode_object_storage_bucket.this.cors_enabled == true
    error_message = "cors_enabled should reach the resource"
  }

  assert {
    condition     = linode_object_storage_bucket.this.endpoint_type == "E3"
    error_message = "endpoint_type should reach the resource"
  }

  assert {
    condition     = linode_object_storage_bucket.this.versioning == true
    error_message = "versioning should reach the resource"
  }

  assert {
    condition     = linode_object_storage_bucket.this.lifecycle_rule[0].expiration[0].days == 30
    error_message = "lifecycle_rules should reach the resource"
  }

  assert {
    condition     = linode_object_storage_bucket.this.lifecycle_rule[0].noncurrent_version_expiration[0].days == 7
    error_message = "noncurrent_version_expiration should reach the resource"
  }
}

run "rejects_bad_acl" {
  command = plan

  variables {
    acl = "public" # not a canned ACL
  }

  expect_failures = [var.acl]
}

run "rejects_bad_endpoint_type" {
  command = plan

  variables {
    endpoint_type = "E9" # not an endpoint type
  }

  expect_failures = [var.endpoint_type]
}

run "rejects_nonpositive_lifecycle_days" {
  command = plan

  variables {
    lifecycle_rules = [{ enabled = true, expiration = { days = 0 } }]
  }

  expect_failures = [var.lifecycle_rules]
}

run "example_basic_plans" {
  command = plan

  module {
    source = "./examples/basic"
  }
}
