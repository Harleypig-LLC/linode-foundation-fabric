resource "linode_vpc" "this" {
  label       = var.label
  region      = var.region
  description = var.description
  ipv4        = var.ipv4
  ipv6        = var.ipv6
  vpc_type    = var.vpc_type
}
