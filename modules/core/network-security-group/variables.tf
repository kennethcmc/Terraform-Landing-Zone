variable "nsg_name" {
  type        = string
  description = "Name of the NSG"
}

variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "allowed_gbc_source_cidrs" {
  type        = list(string)
  description = "List of source IPs allowed for RDP"
}

variable "rdp_port" {
  type    = number
  default = 3389
}

variable "nic_id" {
  type        = string
  description = "NIC ID of the VM"
}
