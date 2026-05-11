variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "gateway_address" { type = string }
variable "address_space" { type = list(string) }
variable "bgp_asn" { type = number }
variable "bgp_peer_ip" { type = string }
variable "tags" {
  type        = map(string)
  description = "Tags to apply to the resource"
  default     = {}
}
