locals {
  # An empty set is sent as null: [] reads as a change from the instance's
  # current addresses and, ipv4 being ForceNew, would replace it.
  ipv4 = length(coalesce(var.ipv4, [])) > 0 ? var.ipv4 : null
}

resource "linode_instance" "instance" {
  region                             = var.region
  type                               = var.type
  label                              = var.label
  tags                               = var.tags
  private_ip                         = var.private_ip
  shared_ipv4                        = var.shared_ipv4
  ipv4                               = local.ipv4
  image                              = var.image
  root_pass                          = var.root_pass
  authorized_keys                    = var.authorized_keys
  authorized_users                   = var.authorized_users
  stackscript_id                     = var.stackscript_id
  stackscript_data                   = var.stackscript_data
  swap_size                          = var.swap_size
  backups_enabled                    = var.backups_enabled
  watchdog_enabled                   = var.watchdog_enabled
  booted                             = var.booted
  migration_type                     = var.migration_type
  maintenance_policy                 = var.maintenance_policy
  firewall_id                        = var.firewall_id
  disk_encryption                    = var.disk_encryption
  backup_id                          = var.backup_id
  resize_disk                        = var.resize_disk
  placement_group_externally_managed = var.placement_group_externally_managed
  interface_generation               = var.interface_generation
  network_helper                     = var.network_helper

  dynamic "metadata" {
    for_each = var.metadata != null ? [var.metadata] : []
    content {
      user_data = base64encode(metadata.value.user_data)
    }
  }

  dynamic "placement_group" {
    for_each = var.placement_group_id != null ? [var.placement_group_id] : []
    content {
      id = placement_group.value
    }
  }

  dynamic "alerts" {
    for_each = var.alerts != null ? [var.alerts] : []
    content {
      cpu            = alerts.value.cpu
      network_in     = alerts.value.network_in
      network_out    = alerts.value.network_out
      transfer_quota = alerts.value.transfer_quota
      io             = alerts.value.io
    }
  }

  dynamic "timeouts" {
    for_each = var.timeouts != null ? [var.timeouts] : []
    content {
      create = timeouts.value.create
      update = timeouts.value.update
      delete = timeouts.value.delete
    }
  }

  lifecycle {
    precondition {
      condition     = !(var.interface_generation == "linode" && var.firewall_id != null)
      error_message = "firewall_id cannot be set when interface_generation is linode; the API reserves it for legacy configuration profile interfaces. Attach the firewall to the Linode's interface instead, through linode_interface's firewall_id."
    }
  }
}
