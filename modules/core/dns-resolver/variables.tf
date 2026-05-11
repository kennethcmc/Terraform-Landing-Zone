variable "name" {
  description = "Name of the DNS Private Resolver."
  type        = string
}

variable "resource_group_name" {
  description = "Name of the resource group."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "virtual_network_id" {
  description = "ID of the Virtual Network where the resolver will be attached."
  type        = string
}

variable "inbound_subnet_id" {
  description = "ID of the delegated subnet for the inbound endpoint."
  type        = string
}

variable "inbound_endpoint_name" {
  description = "Name of the inbound endpoint."
  type        = string
  default     = "inbound-endpoint"
}

variable "tags" {
  description = "Tags to apply to resources."
  type        = map(string)
  default     = {}
}
