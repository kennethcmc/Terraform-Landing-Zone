variable "name" {
  type = string
}

variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "tenant_id" {
  type = string
}

variable "sku_name" {
  type    = string
  default = "standard"
}

variable "enable_rbac_authorization" {
  type    = bool
  default = true
}

variable "purge_protection_enabled" {
  type    = bool
  default = true
}

variable "soft_delete_retention_days" {
  type    = number
  default = 90
}

variable "public_network_access_enabled" {
  type    = bool
  default = true
}

variable "network_acls" {
  type = object({
    bypass                     = optional(string)       # e.g., "AzureServices"
    default_action             = optional(string)       # "Allow" or "Deny"
    ip_rules                   = optional(list(string)) # list of CIDRs
    virtual_network_subnet_ids = optional(list(string)) # list of subnet IDs
  })
  default = null
}

variable "tags" {
  type    = map(string)
  default = {}
}
