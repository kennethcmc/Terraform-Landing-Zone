variable "name" {
  type        = string
  description = "ACR name (globally unique)"
}

variable "location" {
  type = string
}

variable "resource_group" {
  type = string
}

variable "sku" {
  type    = string
  default = "Premium"
}

variable "admin_enabled" {
  type    = bool
  default = false
}

variable "public_network_access_enabled" {
  type        = bool
  description = "Enable the ACR public endpoint."
  default     = true
}

variable "allowed_ip_cidrs" {
  type        = list(string)
  description = "Public IP/CIDR allowlist for ACR firewall."
  default     = []
}

variable "tags" {
  type    = map(string)
  default = {}
}
