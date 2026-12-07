# Plans the composed DNS example under a mock provider: no token, no real
# infrastructure. Run: terraform -chdir=examples/dns test

mock_provider "linode" {}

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
