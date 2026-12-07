# NOTE: Object Storage region IDs use the cluster style (e.g. us-east-1,
# eu-central-1) and differ from compute region IDs (us-east). The value here
# must match the bucket's S3 endpoint host (us-east-1 -> us-east-1.linodeobjects.com).
variable "region" {
  description = "The Object Storage region (cluster) the bucket lives in, e.g. us-east-1."
  type        = string

  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+(-[0-9]+)?$", var.region))
    error_message = "Region must look like an Object Storage region/cluster id, e.g. us-east-1 or eu-central-1."
  }
}

variable "label" {
  description = "The globally-unique name (label) of the bucket."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.label))
    error_message = "Bucket label must be 3-63 chars: lowercase letters, digits, dots, or hyphens, starting and ending alphanumeric (S3 bucket naming)."
  }
}

variable "acl" {
  description = "The bucket's canned ACL: private, public-read, authenticated-read or public-read-write. Null (the default) leaves the provider's private."
  type        = string
  default     = null

  validation {
    condition     = var.acl == null || contains(["private", "public-read", "authenticated-read", "public-read-write"], coalesce(var.acl, "private"))
    error_message = "acl must be one of private, public-read, authenticated-read or public-read-write."
  }
}

variable "cors_enabled" {
  description = "If true, the bucket allows CORS from all origins. Null (the default) leaves it to the API."
  type        = bool
  default     = null
}

variable "endpoint_type" {
  description = "The S3 endpoint type the bucket is created on: E0, E1, E2 or E3. Null (the default) lets the API choose the region's. Changing it replaces the bucket."
  type        = string
  default     = null

  validation {
    condition     = var.endpoint_type == null || contains(["E0", "E1", "E2", "E3"], coalesce(var.endpoint_type, "E0"))
    error_message = "endpoint_type must be one of E0, E1, E2 or E3."
  }
}

variable "versioning" {
  description = "Whether object versioning is enabled. Null (the default) leaves it to the API. Needs Object Storage keys on the provider (obj_access_key and obj_secret_key, or obj_use_temp_keys)."
  type        = bool
  default     = null
}

variable "lifecycle_rules" {
  description = "Lifecycle rules applied to the bucket. Each rule needs enabled; expiration sets one of date, days or expired_object_delete_marker. Needs Object Storage keys on the provider, as versioning does."
  type = list(object({
    id                                     = optional(string)
    enabled                                = bool
    prefix                                 = optional(string)
    abort_incomplete_multipart_upload_days = optional(number)
    expiration = optional(object({
      date                         = optional(string)
      days                         = optional(number)
      expired_object_delete_marker = optional(bool)
    }))
    noncurrent_version_expiration = optional(object({
      days = number
    }))
  }))
  default = []

  validation {
    condition = alltrue([
      for r in var.lifecycle_rules : alltrue([
        for d in compact([
          try(tostring(r.abort_incomplete_multipart_upload_days), null),
          try(tostring(r.expiration.days), null),
          try(tostring(r.noncurrent_version_expiration.days), null),
        ]) : tonumber(d) > 0
      ])
    ])
    error_message = "Each lifecycle rule's day counts must be positive integers."
  }
}
