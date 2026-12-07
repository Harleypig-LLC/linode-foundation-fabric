variable "label" {
  description = "The label of the Linode Volume."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9][a-zA-Z0-9_-]*$", var.label))
    error_message = "Label must start with an alphanumeric character and can only contain alphanumeric characters, hyphens, and underscores."
  }

  validation {
    condition     = length(var.label) >= 3 && length(var.label) <= 32
    error_message = "Label must be between 3 and 32 characters long."
  }
}

variable "size" {
  description = "Size of the Volume in GB."
  type        = number

  validation {
    condition     = var.size >= 10 && var.size <= 10240
    error_message = "Volume size must be between 10 GB and 10240 GB (10 TB)."
  }
}

variable "region" {
  description = "The region where this volume will be deployed."
  type        = string

  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+(-[0-9]+)?$", var.region))
    error_message = "Region must be a valid Linode region id, e.g. us-east, us-mia or jp-tyo-3."
  }
}

variable "encryption" {
  description = "Whether Block Storage Disk Encryption is enabled or disabled on the volume: enabled or disabled. Null leaves it to the provider, which plans enabled on create. Changing it on an existing volume forces replacement, destroying the volume and its data."
  type        = string
  default     = null

  validation {
    condition     = var.encryption == null ? true : contains(["enabled", "disabled"], var.encryption)
    error_message = "encryption must be enabled or disabled."
  }
}

variable "linode_id" {
  description = "The Linode ID to attach the volume to."
  type        = number
  default     = null

  validation {
    condition     = var.linode_id == null || var.linode_id > 0
    error_message = "Linode ID must be a positive integer when specified."
  }
}

variable "tags" {
  description = "An array of tags applied to this object."
  type        = list(string)
  default     = []

  validation {
    condition     = length(var.tags) <= 64
    error_message = "A maximum of 64 tags can be applied to a volume."
  }

  validation {
    condition = alltrue([
      for tag in var.tags : can(regex("^[a-zA-Z0-9:_-]+$", tag)) && length(tag) >= 3 && length(tag) <= 50
    ])
    error_message = "Each tag must be 3-50 characters long and contain only alphanumeric characters, colons, hyphens, and underscores."
  }
}

variable "timeouts" {
  description = "The timeouts configuration for the Linode volume."
  type = object({
    create = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null

  validation {
    condition = var.timeouts == null || alltrue([
      for timeout in values(var.timeouts) : timeout == null || can(regex("^[0-9]+[smh]$", timeout))
    ])
    error_message = "Timeout values must be in the format of number followed by 's' (seconds), 'm' (minutes), or 'h' (hours)."
  }
}

variable "source_volume_id" {
  description = "The ID of a volume to clone. The clone takes region from the source, so region must match it, and size must be at least the source's. Null (the default) creates an empty volume. Setting or changing it to a non-null value replaces the volume."
  type        = number
  default     = null

  validation {
    condition     = var.source_volume_id == null || var.source_volume_id > 0
    error_message = "source_volume_id must be a positive integer when specified."
  }
}
