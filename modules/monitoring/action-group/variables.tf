variable "action_group_name" {
  description = "Name of the Action Group."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to host the Action Group."
  type        = string
}

variable "short_name" {
  description = "Short name for Action Group (<= 12 chars)."
  type        = string
  default     = "dtiops"
  validation {
    condition     = length(var.short_name) <= 12 && length(var.short_name) > 0
    error_message = "short_name must be 1–12 characters."
  }
}

variable "email_addresses" {
  description = "List of email addresses to receive alerts."
  type        = list(string)
  validation {
    condition     = alltrue([for e in var.email_addresses : can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", e))])
    error_message = "All entries in email_addresses must be valid email addresses."
  }
}

variable "tags" {
  description = "Resource tags."
  type        = map(string)
  default     = {}
}
