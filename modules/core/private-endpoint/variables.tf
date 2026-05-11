variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "subnet_id" { type = string }
variable "private_connection_resource_alias" { 
  type        = string
  description = "The alias of the Private Link Service (e.g., from Snowflake SYSTEM$GET_PRIVATELINK_CONFIG)"
}
variable "request_message" {
  type        = string
  default     = "Please approve this Private Endpoint connection."
}
variable "tags" {
  type    = map(string)
  default = {}
}
