# Linode Volume Terraform Module

This module creates and manages Linode volumes with optional attachment to
instances.

## Usage

```hcl
module "volume" {
  source = "github.com/Harleypig-LLC/linode-foundation-fabric//modules/linode_volume?ref=v3.4.0"

  label     = "my-volume"
  size      = 50
  region    = "us-central"
  linode_id = 12345 # Optional - for immediate attachment
  tags      = ["storage", "production"]
}
```

## Volume Resizing

This module supports volume resizing by updating the `size` parameter.

### Restrictions

- **Volumes can only be increased in size.** Linode does not support
  shrinking volumes.
- The module accepts sizes from 10 GB to 16,384 GB. Akamai's
  [Block Storage documentation][block] gives the 10 GB minimum and a maximum
  of 16 TB, its [resize guide][resize] gives the maximum as 16,384 GB, and
  the [Linode API reference][api-resize] gives it as 10,240 GB (all read
  2026-12-28). Akamai's pages disagree, and the API has the final say at
  apply: a size above 10,240 GB passes this module's check but may still be
  refused.
- **If the volume is attached to a Linode, power the Linode off before the
  resize** and back on afterwards, as Akamai's [resize guide][resize] says.
  The [API reference][api-resize] does not mention powering off; it requires
  only that the volume's `status` is `active` (both read 2026-12-28). This
  module does not power the Linode off for you.

### Filesystem Expansion

**Note**: If the instance boots from a golden image (a prepared disk image
that new instances are cloned from) with automatic volume management built
in, filesystem expansion is handled automatically. The system detects
volume resizes and expands the filesystem without manual intervention.

For manual expansion (if the image does not manage volumes), wait until the
Linode is back on, then use the commands below for your filesystem. For ext2,
ext3 or ext4, follow the [resize guide][resize]: unmount the volume, run
`e2fsck -f` on it, run `resize2fs`, then mount it again.

```bash
# For ext2, ext3 and ext4 filesystems
sudo umount /dev/disk/by-id/scsi-0Linode_Volume_volume-label
sudo e2fsck -f /dev/disk/by-id/scsi-0Linode_Volume_volume-label
sudo resize2fs /dev/disk/by-id/scsi-0Linode_Volume_volume-label
sudo mount /dev/disk/by-id/scsi-0Linode_Volume_volume-label /mnt/volume-mount-point

# For XFS filesystems
sudo xfs_growfs /mnt/volume-mount-point
```

### Resize Example

```hcl
# Before
module "volume" {
  source = "github.com/Harleypig-LLC/linode-foundation-fabric//modules/linode_volume?ref=v3.4.0"

  label  = "my-volume"
  size   = 25 # GB
  region = "us-central"
}

# After - resize to 50 GB
module "volume" {
  source = "github.com/Harleypig-LLC/linode-foundation-fabric//modules/linode_volume?ref=v3.4.0"

  label  = "my-volume"
  size   = 50 # Increased from 25 GB
  region = "us-central"

  timeouts = {
    update = "15m" # Optional: longer timeout for large resizes
  }
}
```

[block]: https://techdocs.akamai.com/cloud-computing/docs/block-storage
[api-resize]: https://techdocs.akamai.com/linode-api/reference/post-resize-volume
[resize]: https://techdocs.akamai.com/cloud-computing/docs/resize-a-volume

<!-- BEGIN_TF_DOCS -->
<!-- markdownlint-capture -->
<!-- markdownlint-disable -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11 |
| <a name="requirement_linode"></a> [linode](#requirement\_linode) | ~> 4.7 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_linode"></a> [linode](#provider\_linode) | ~> 4.7 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [linode_volume.this](https://registry.terraform.io/providers/linode/linode/latest/docs/resources/volume) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_label"></a> [label](#input\_label) | The label of the Linode Volume. | `string` | n/a | yes |
| <a name="input_region"></a> [region](#input\_region) | The region where this volume will be deployed. | `string` | n/a | yes |
| <a name="input_size"></a> [size](#input\_size) | Size of the Volume in GB. | `number` | n/a | yes |
| <a name="input_encryption"></a> [encryption](#input\_encryption) | Whether Block Storage Disk Encryption is enabled or disabled on the volume: enabled or disabled. Null leaves it to the provider, which plans enabled on create. Changing it on an existing volume forces replacement, destroying the volume and its data. | `string` | `null` | no |
| <a name="input_linode_id"></a> [linode\_id](#input\_linode\_id) | The Linode ID to attach the volume to. | `number` | `null` | no |
| <a name="input_source_volume_id"></a> [source\_volume\_id](#input\_source\_volume\_id) | The ID of a volume to clone. The clone takes region from the source, so region must match it, and size must be at least the source's. Null (the default) creates an empty volume. Setting or changing it to a non-null value replaces the volume. | `number` | `null` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | An array of tags applied to this object. | `list(string)` | `[]` | no |
| <a name="input_timeouts"></a> [timeouts](#input\_timeouts) | The timeouts configuration for the Linode volume. | <pre>object({<br/>    create = optional(string)<br/>    update = optional(string)<br/>    delete = optional(string)<br/>  })</pre> | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_filesystem_path"></a> [filesystem\_path](#output\_filesystem\_path) | The full filesystem path for the Volume based on the Volume's label. |
| <a name="output_id"></a> [id](#output\_id) | The unique ID of this Volume. |
| <a name="output_label"></a> [label](#output\_label) | The label of the Linode Volume. |
| <a name="output_linode_id"></a> [linode\_id](#output\_linode\_id) | If a volume is attached to a specific Linode, the ID of that Linode will be displayed here. |
| <a name="output_region"></a> [region](#output\_region) | The region where this volume resides. |
| <a name="output_size"></a> [size](#output\_size) | The size of the Volume in GB. |
| <a name="output_status"></a> [status](#output\_status) | The status of the volume, indicating if it's active or if any action is needed. |
| <a name="output_tags"></a> [tags](#output\_tags) | An array of tags applied to this object. |
<!-- markdownlint-restore -->
<!-- END_TF_DOCS -->

## Notes

- A volume created without a `linode_id` is unattached; set `linode_id` later
  to attach it in place, without replacing the volume
- Removing `linode_id` again does not detach the volume: the plan shows no
  change
- Volume labels must be unique within your Linode account
- Filesystem expansion after resizing must be handled separately
