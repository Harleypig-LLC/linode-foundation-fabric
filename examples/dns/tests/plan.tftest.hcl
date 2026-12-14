# Plans the composed DNS example under a mock provider: no token, no real
# infrastructure. Run: terraform -chdir=examples/dns test

# The records module takes domain_id as a number. OpenTofu's mock provider
# fills a computed string such as the domain's id with random letters at
# plan time, which cannot convert; Terraform leaves it unknown at plan. A
# numeric default, as the real API returns, serves both.
mock_provider "linode" {
  mock_resource "linode_domain" {
    defaults = {
      id = "1234567"
    }
  }
}

run "dns_example_plans" {
  command = plan

  assert {
    condition     = length(module.records.record_ids) == 3
    error_message = "expected an A record per host plus the MX record"
  }

  assert {
    condition     = length(module.rdns.rdns_ids) == 2
    error_message = "expected one reverse DNS entry per host"
  }
}
