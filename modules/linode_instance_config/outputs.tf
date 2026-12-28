output "id" {
  description = "The unique ID of this Instance Config."
  value       = linode_instance_config.this.id
}

output "kernel" {
  description = "The ID of the kernel this config profile boots."
  value       = linode_instance_config.this.kernel
}
