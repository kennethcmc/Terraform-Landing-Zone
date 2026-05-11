variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "gateway_subnet_id" { type = string }
variable "sku" {
  type    = string
  default = "VpnGw1"
}
variable "bgp_asn" { type = number }
variable "apipa_addresses" {
  type    = list(string)
  default = []
}
variable "tags" {
  description = "Tags for resources."
  type        = map(string)
  default     = {}
}
