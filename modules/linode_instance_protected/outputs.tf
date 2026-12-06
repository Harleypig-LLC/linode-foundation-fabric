output "instance_id" {
  description = "The ID of the Linode instance."
  value       = linode_instance.instance.id
}

# ipv4 is a set, so its order is lexicographic, not public-first: with
# private_ip on, element 0 is the private address whenever it sorts first.
locals {
  public_ipv4 = [
    for ip in sort(linode_instance.instance.ipv4) : ip
    if ip != linode_instance.instance.private_ip_address
  ]
}

output "instance_ip_address" {
  description = "The public IPv4 address of the Linode instance: an address from its ipv4 set other than private_ip_address. Where the Linode holds more than one public IPv4 (a reserved IP, an additional address), this is the lowest in lexicographic order, which is stable across runs but not necessarily the one Linode assigned first; read the reserved address from its own module where that matters. Null if the Linode has no public IPv4."
  value       = length(local.public_ipv4) > 0 ? local.public_ipv4[0] : null
}

output "instance_ipv6" {
  description = "The IPv6 SLAAC address of the Linode instance, as the API reports it: with its /128 prefix length, which an AAAA record needs stripped (split(\"/\", ...)[0])."
  value       = linode_instance.instance.ipv6
}

output "instance_private_ip_address" {
  description = "The private IP address of the Linode instance, if enabled."
  value       = linode_instance.instance.private_ip_address
}

output "has_user_data" {
  description = "Whether the Linode instance was created with user data (metadata.user_data)."
  value       = linode_instance.instance.has_user_data
}

output "instance_status" {
  description = "The status of the Linode instance."
  value       = linode_instance.instance.status
}

output "interface_generation" {
  description = "The interface model the Linode runs on (linode or legacy_config), as the API reports it. Pass it to linode_instance_config's interface_generation, so a Linode the account put on Linode Interfaces by default is still treated as one."
  value       = linode_instance.instance.interface_generation
}
