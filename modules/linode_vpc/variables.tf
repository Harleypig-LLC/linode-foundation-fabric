variable "label" {
  description = "The label of the VPC. Only contains ascii letters, digits and dashes"
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9][a-zA-Z0-9-]*$", var.label))
    error_message = "Label must start with an alphanumeric character and can only contain ascii letters, digits, and dashes."
  }

  validation {
    condition     = length(var.label) >= 1 && length(var.label) <= 64
    error_message = "Label must be between 1 and 64 characters long."
  }
}

variable "region" {
  description = "The region of the VPC."
  type        = string

  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+(-[0-9]+)?$", var.region))
    error_message = "Region must be a valid Linode region id, e.g. us-east, us-mia or jp-tyo-3."
  }
}

variable "description" {
  description = "The user-defined description of this VPC."
  type        = string
  default     = null

  validation {
    condition     = var.description == null || length(coalesce(var.description, "")) <= 255
    error_message = "Description must be 255 characters or fewer."
  }
}

variable "ipv4" {
  description = "The IPv4 configuration of this VPC: the range, as an IPv4 CIDR, its subnets are drawn from. Null lets the API assign the default."
  type = list(object({
    range = string
  }))
  default = null

  validation {
    condition     = var.ipv4 == null || alltrue([for v in coalesce(var.ipv4, []) : can(cidrnetmask(v.range))])
    error_message = "Each ipv4 range must be an IPv4 CIDR, e.g. 10.0.0.0/16."
  }
}

variable "ipv6" {
  description = "The IPv6 configuration of this VPC."
  type = list(object({
    allocation_class = optional(string)
    range            = optional(string)
  }))
  default = []

  validation {
    condition     = length(var.ipv6) <= 1
    error_message = "At most one ipv6 configuration block may be specified."
  }
}

variable "vpc_type" {
  description = "The type of the VPC: regular or rdma. Null means regular. The rdma type may not be available to all accounts."
  type        = string
  default     = null

  validation {
    condition     = var.vpc_type == null || contains(["regular", "rdma"], coalesce(var.vpc_type, "regular"))
    error_message = "vpc_type must be regular or rdma."
  }
}
