variable "name" {
  description = "VM name"
  type        = string
}

variable "location" {
  description = "Azure region"
  type        = string
}

variable "resource_group_name" {
  description = "Target resource group"
  type        = string
}

variable "subnet_id" {
  description = "Subnet ID where NIC will be placed"
  type        = string
}

variable "admin_username" {
  description = "Local admin username"
  type        = string
}

variable "admin_password" {
  description = "Local admin password (testing only; use Key Vault in prod)"
  type        = string
  sensitive   = true
}

variable "vm_size" {
  description = "VM size"
  type        = string
  default     = "Standard_B2ms"
}

variable "tags" {
  description = "Resource tags"
  type        = map(string)
  default     = {}
}

variable "enable_public_ip" {
  description = "Whether to attach a public IP to the NIC"
  type        = bool
  default     = true
}

variable "public_ip_sku" {
  description = "Public IP SKU (Basic or Standard)"
  type        = string
  default     = "Basic"
}

variable "public_ip_allocation" {
  description = "Public IP allocation method (Dynamic or Static)"
  type        = string
  default     = "Dynamic"
}

variable "os_disk_size_gb" {
  description = "OS disk size"
  type        = number
  default     = 128
}

variable "zone" {
  description = "Availability Zone (optional)"
  type        = string
  default     = null
}

