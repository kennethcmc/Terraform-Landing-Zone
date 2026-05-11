resource "azurerm_monitor_activity_log_alert" "this" {
  name                = var.rule_name
  resource_group_name = var.resource_group_name
  location            = var.location
  scopes              = ["/subscriptions/${var.subscription_id}"]
  description         = var.description
  enabled             = var.enabled

  criteria {
    category      = var.category
    resource_type = var.resource_type
  }

  action {
    action_group_id = var.action_group_id
  }

  tags = var.tags
}
