<!-- BEGIN_TF_DOCS -->
<!-- markdownlint-capture -->
<!-- markdownlint-disable -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11 |
| <a name="requirement_linode"></a> [linode](#requirement\_linode) | ~> 4.10 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_linode"></a> [linode](#provider\_linode) | ~> 4.10 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [linode_domain.domains](https://registry.terraform.io/providers/linode/linode/latest/docs/resources/domain) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_domains"></a> [domains](#input\_domains) | Domain data. | <pre>map(object({<br/>    domain    = string<br/>    soa_email = string<br/><br/>    description = optional(string)<br/>    expire_sec  = optional(number)<br/>    refresh_sec = optional(number)<br/>    retry_sec   = optional(number)<br/>    status      = optional(string)<br/>    tags        = optional(list(string))<br/>    ttl_sec     = optional(number)<br/>  }))</pre> | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_domain_ids"></a> [domain\_ids](#output\_domain\_ids) | A map of domain names to their respective Linode domain IDs. |
<!-- markdownlint-restore -->
<!-- END_TF_DOCS -->
