variable "vnet_name" {
  description = "Name of the Virtual Network."
  type        = string
}

variable "vnet_address_space" {
  description = "Address space for the VNet."
  type        = list(string)
}


variable "subnets" {
  description = "Map of subnet names to address prefixes."
  type        = map(list(string))
}

variable "allowed_gbc_source_cidrs" {
  description = "List of CIDRs allowed to SSH and RDP."
  type        = list(string)
  default     = []
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name where network resources will be created."
  type        = string
}

variable "tags" {
  description = "Tags for resources."
  type        = map(string)
  default     = {}
}

variable "gcp_address_space" {
  description = "CIDR range for GCP network to allow all traffic."
  type        = string
}

variable "webapp_subnet_names" {
  description = "List of WebApp subnet names for this environment"
  type        = list(string)
  default     = []
}

variable "aca_subnet_names" {
  description = "List of ACA/Backend subnet names for this environment"
  type        = list(string)
  default     = []
}

variable "aci_subnet_map" {
  description = "Map of ACI subnet names to their parent ACA subnet name. ACI subnets share the parent project's NSG and Route Table."
  type        = map(string)
  default     = {}
}

variable "vm_subnet_name" {
  description = "Name of the VM/Jumpbox subnet to allow access for testing"
  type        = string
}

variable "dns_inbound_subnet_names" {
  description = "List of DNS Inbound subnet names for this environment"
  type        = list(string)
  default     = []
}

variable "restricted_environment_cidrs" {
  description = "List of global environment CIDRs (like UAT/Prod) to always block"
  type        = list(string)
  default     = []
}

variable "projects_blocking_gcp" {
  description = "List of ACA subnet names that should NOT have access to GCP"
  type        = list(string)
  default     = []
}
variable "company_network_cidrs" {
  description = "CIDRs for the on-prem company network"
  type        = list(string)
  default     = []
}

variable "appgw_subnet_name" {
  type        = string
  description = "Name of the dedicated Application Gateway subnet to exclude from base NSG"
  default     = ""
}
variable "appgw_pl_subnet_name" {
  type        = string
  description = "Name of the dedicated Private Link subnet for the App Gateway"
  default     = ""
}
