variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "vpn_gateway_id" { type = string }
variable "local_network_gateway_id" { type = string }
variable "shared_key" { type = string }
variable "bgp_enabled" {
  type    = bool
  default = false
}
variable "tags" {
  type        = map(string)
  description = "Tags to apply to the resource"
  default     = {}
}
