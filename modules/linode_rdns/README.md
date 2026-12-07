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
| [linode_rdns.rdns](https://registry.terraform.io/providers/linode/linode/latest/docs/resources/rdns) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_rdns"></a> [rdns](#input\_rdns) | Reverse DNS entries. wait\_for\_available, when true, retries the assignment within the operation timeout; null leaves it to the provider. | <pre>map(object({<br/>    address            = string<br/>    rdns               = string<br/>    wait_for_available = optional(bool)<br/>  }))</pre> | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_rdns_ids"></a> [rdns\_ids](#output\_rdns\_ids) | A map of RDNS keys to their respective Linode RDNS record IDs. |
<!-- markdownlint-restore -->
<!-- END_TF_DOCS -->
