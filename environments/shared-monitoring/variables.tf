variable "subscription_id" {
  description = "Azure subscription ID to monitor."
  type        = string
}

variable "location" {
  description = "Azure region for the monitoring resource group (if created)."
  type        = string
  default     = "Canada Central"
}

variable "global_location" {
  description = "Region for Activity Log Alerts (provider restriction)."
  type        = string
  default     = "global"
}

variable "resource_group_name" {
  description = "Name of the monitoring resource group."
  type        = string
}

variable "action_group_name" {
  description = "Name of the monitoring resource group."
  type        = string
}

variable "email_addresses" {
  description = "List of email addresses to receive alerts."
  type        = list(string)
}

variable "tags" {
  description = "Common tags applied to resources."
  type        = map(string)
  default     = {}
}
