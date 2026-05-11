variable "resource_group_name" {
  description = "Resource group to host the alert rule."
  type        = string
}

variable "subscription_id" {
  description = "Subscription to monitor (scope for Activity Log Alert)."
  type        = string
}

variable "location" {
  description = "Azure location for the Activity Log Alert resource (use the RG's location)."
  type        = string
}

variable "action_group_id" {
  description = "Target Action Group resource ID."
  type        = string
}

variable "rule_name" {
  description = "Name of the Activity Log Alert rule."
  type        = string
  default     = "ala-servicehealth-all"
}

variable "description" {
  description = "Description for the alert rule."
  type        = string
  default     = "Alert on all Azure Service Health incidents."
}

variable "enabled" {
  description = "Enable/disable the alert rule."
  type        = bool
  default     = true
}

variable "category" {
  description = "The category of the activity log alert (e.g., ServiceHealth, Administrative)."
  type        = string
  default     = "ServiceHealth"
}

variable "resource_type" {
  description = "The specific resource type to monitor. Leave null to monitor all."
  type        = string
  default     = null
}

variable "tags" {
  description = "Resource tags."
  type        = map(string)
  default     = {}
}
