variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "appgw_subnet_id" { type = string }
variable "private_link_subnet_id" { type = string }

variable "backend_fqdns" {
  type        = list(string)
  description = "List of backend FQDNs the AppGW distributes TCP traffic across (e.g., [\"node1.tm-kafka-proxy-dev.generalbank.ca\", \"node2.tm-kafka-proxy-dev.generalbank.ca\"])."
}

variable "ports" {
  type        = list(number)
  description = "TCP ports to expose and forward 1:1 to the backend. One listener/rule/backend-setting is generated per port."
  default     = [8443]
}

variable "private_ip_address" {
  type        = string
  description = "The static private IP address for the App Gateway frontend."
}

variable "tags" {
  type    = map(string)
  default = {}
}
