variable "scope" {
  type = string
}

variable "role_definition_name" {
  type    = string
  default = null
}

variable "role_definition_id" {
  type    = string
  default = null
}

variable "principal_object_id" {
  type = string
}

variable "principal_type" {
  type    = string
  default = "ServicePrincipal"
}

variable "skip_service_principal_aad_check" {
  type    = bool
  default = true
}

variable "delegated_managed_identity_resource_id" {
  type    = string
  default = null
}

variable "condition" {
  type    = string
  default = null
}

variable "condition_version" {
  type    = string
  default = null
}

variable "description" {
  type    = string
  default = null
}

variable "timeout_create" {
  type    = string
  default = "30m"
}

variable "timeout_read" {
  type    = string
  default = "5m"
}

variable "timeout_delete" {
  type    = string
  default = "30m"
}

variable "tags" {
  type    = map(string)
  default = {}
}
