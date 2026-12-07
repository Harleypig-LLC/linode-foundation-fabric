# The provider ties these three to image (AlsoRequires), so a swap or raw disk
# fails to plan if they are sent at all. They keep their [] and {} defaults
# rather than defaulting to null, because each is RequiresReplace: a disk
# created under those defaults holds them in state, and a null would erase it.
locals {
  authorized_keys  = var.image != null ? var.authorized_keys : null
  authorized_users = var.image != null ? var.authorized_users : null
  stackscript_data = var.image != null ? var.stackscript_data : null
}

resource "linode_instance_disk" "this" {
  linode_id        = var.linode_id
  label            = var.label
  size             = var.size
  authorized_keys  = local.authorized_keys
  authorized_users = local.authorized_users
  filesystem       = var.filesystem
  image            = var.image
  root_pass        = var.root_pass
  stackscript_data = local.stackscript_data
  stackscript_id   = var.stackscript_id
}
