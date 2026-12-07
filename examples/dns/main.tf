# A DNS setup composed from three modules: a zone, its records, and reverse
# DNS for the addresses the records point at. One locals block holds the
# host list, so each host is named once and every module reads from it.
#
# Sourced by relative path here so the example tests the working tree; a
# root configuration pins each module by ref instead, e.g.
#   source = "github.com/Harleypig-LLC/linode-foundation-fabric//modules/linode_domain?ref=v3.1.0"

terraform {
  required_version = ">= 1.11"

  required_providers {
    linode = {
      source  = "linode/linode"
      version = "~> 4.10"
    }
  }
}

locals {
  zone      = "example.com"
  soa_email = "hostmaster@example.com"

  hosts = {
    www  = "192.0.2.10"
    mail = "192.0.2.20"
  }
}

module "domain" {
  source = "../../modules/linode_domain"

  domains = {
    (local.zone) = {
      domain    = local.zone
      soa_email = local.soa_email
      ttl_sec   = 300
    }
  }
}

module "records" {
  source = "../../modules/linode_domain_record"

  records = merge(
    {
      for name, ip in local.hosts : name => {
        domain_id   = module.domain.domain_ids[local.zone]
        record_type = "A"
        name        = name
        target      = ip
        ttl_sec     = 300
      }
    },
    {
      mx = {
        domain_id   = module.domain.domain_ids[local.zone]
        record_type = "MX"
        target      = "mail.${local.zone}"
        priority    = 10
      }
    },
  )
}

# Reverse DNS succeeds only once the forward record resolves, so it waits on
# the records module.
module "rdns" {
  source = "../../modules/linode_rdns"

  rdns = {
    for name, ip in local.hosts : name => {
      address            = ip
      rdns               = "${name}.${local.zone}"
      wait_for_available = true
    }
  }

  depends_on = [module.records]
}
