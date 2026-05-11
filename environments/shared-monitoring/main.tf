# ─────────────────────────────────────────────────────────────────────────────
# Always CREATE the RG (no flag)
# ─────────────────────────────────────────────────────────────────────────────
resource "azurerm_resource_group" "monitoring" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

locals {
  monitoring_rg_name = azurerm_resource_group.monitoring.name

  # List of compute resources we want individual alerts for
  compute_resource_types = [
    "Microsoft.Web/sites",
    "Microsoft.ContainerInstance/containerGroups",
    "Microsoft.App/containerApps",
    "Microsoft.Compute/virtualMachines",
    "Microsoft.DurableTask/schedulers",
    "Microsoft.Network/applicationGateways"
  ]
}

module "action_group" {
  source              = "../../modules/monitoring/action-group"
  action_group_name   = var.action_group_name
  resource_group_name = local.monitoring_rg_name
  short_name          = "ag-dti"
  email_addresses     = var.email_addresses
  tags                = var.tags
}

# 1. Service Health Alert
module "service_health_alert" {
  source              = "../../modules/monitoring/activity-log-alerts"
  resource_group_name = local.monitoring_rg_name
  subscription_id     = var.subscription_id
  action_group_id     = module.action_group.id
  location            = var.global_location

  rule_name   = "ala-servicehealth-all"
  description = "Alert on all Azure Service Health incidents."
  category    = "ServiceHealth"
  tags        = var.tags
}

# 2. Global Compute Alerts (Loops through the local list)
module "compute_activity_alert" {
  source   = "../../modules/monitoring/activity-log-alerts"
  for_each = toset(local.compute_resource_types)

  resource_group_name = local.monitoring_rg_name
  subscription_id     = var.subscription_id
  action_group_id     = module.action_group.id
  location            = var.global_location

  # Dynamically names the rule (e.g., "ala-activity-Microsoft.Web-sites")
  rule_name     = "ala-activity-${replace(each.key, "/", "-")}"
  description   = "Triggers on administrative actions (restarts, deployments, updates) for ${each.key}."
  category      = "Administrative"
  resource_type = each.key

  tags = var.tags
}

output "monitoring_resource_group_name" { value = local.monitoring_rg_name }
output "action_group_id" { value = module.action_group.id }
