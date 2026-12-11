# Linode Object Storage Bucket Terraform Module

Creates and manages a single Linode Object Storage bucket.

Note that a bucket used to hold a Terraform state backend cannot be managed by
the same configuration whose state lives inside it — provision that bucket out
of band.

## Usage

```hcl
module "state_bucket" {
  source = "github.com/Harleypig-LLC/linode-foundation-fabric//modules/linode_object_storage_bucket?ref=v3.1.0"

  region = "us-east"
  label  = "harleypig-terraform-state"
}
```

## Notes

- **Region, not cluster.** `region` takes a Linode region id (`us-east`,
  `us-mia`), the same kind the compute modules take. An Object Storage
  cluster id (`us-east-1`) is a different identifier and is not what the
  provider's `region` argument expects. The S3 endpoint the bucket is
  reached on is computed: read it from the `s3_endpoint` output.
- **Private by default.** With `acl` unset the bucket takes the provider's
  default `private` ACL, which suits a state bucket. `versioning` and
  `lifecycle_rules` are off unless set.
- **Authentication.** Bucket operations authenticate with an Object Storage
  access key (separate from the Linode API token). `versioning` and
  `lifecycle_rules` need one on the provider: `obj_access_key` and
  `obj_secret_key`, or `obj_use_temp_keys = true`. The module takes no keys
  of its own, so none reaches its state.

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
| [linode_object_storage_bucket.this](https://registry.terraform.io/providers/linode/linode/latest/docs/resources/object_storage_bucket) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_label"></a> [label](#input\_label) | The globally-unique name (label) of the bucket. | `string` | n/a | yes |
| <a name="input_region"></a> [region](#input\_region) | The Linode region id the bucket lives in, e.g. us-east or us-mia. | `string` | n/a | yes |
| <a name="input_acl"></a> [acl](#input\_acl) | The bucket's canned ACL: private, public-read, authenticated-read or public-read-write. Null (the default) leaves the provider's private. | `string` | `null` | no |
| <a name="input_cors_enabled"></a> [cors\_enabled](#input\_cors\_enabled) | If true, the bucket allows CORS from all origins. Null (the default) leaves it to the API. | `bool` | `null` | no |
| <a name="input_endpoint_type"></a> [endpoint\_type](#input\_endpoint\_type) | The S3 endpoint type the bucket is created on: E0, E1, E2 or E3. Null (the default) lets the API choose the region's. Changing it replaces the bucket. | `string` | `null` | no |
| <a name="input_lifecycle_rules"></a> [lifecycle\_rules](#input\_lifecycle\_rules) | Lifecycle rules applied to the bucket. Each rule needs enabled; expiration sets one of date, days or expired\_object\_delete\_marker. Needs Object Storage keys on the provider, as versioning does. | <pre>list(object({<br/>    id                                     = optional(string)<br/>    enabled                                = bool<br/>    prefix                                 = optional(string)<br/>    abort_incomplete_multipart_upload_days = optional(number)<br/>    expiration = optional(object({<br/>      date                         = optional(string)<br/>      days                         = optional(number)<br/>      expired_object_delete_marker = optional(bool)<br/>    }))<br/>    noncurrent_version_expiration = optional(object({<br/>      days = number<br/>    }))<br/>  }))</pre> | `[]` | no |
| <a name="input_versioning"></a> [versioning](#input\_versioning) | Whether object versioning is enabled. Null (the default) leaves it to the API. Needs Object Storage keys on the provider (obj\_access\_key and obj\_secret\_key, or obj\_use\_temp\_keys). | `bool` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_hostname"></a> [hostname](#output\_hostname) | The hostname where this bucket can be accessed (label.region.linodeobjects.com). |
| <a name="output_id"></a> [id](#output\_id) | The unique ID of this bucket. |
| <a name="output_label"></a> [label](#output\_label) | The label of the bucket. |
| <a name="output_region"></a> [region](#output\_region) | The region the bucket resides in. |
| <a name="output_s3_endpoint"></a> [s3\_endpoint](#output\_s3\_endpoint) | The S3 endpoint URL for the bucket. |
<!-- markdownlint-restore -->
<!-- END_TF_DOCS -->
