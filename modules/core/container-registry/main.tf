resource "azurerm_container_registry" "acr" {
  name                = var.name
  location            = var.location
  resource_group_name = var.resource_group
  sku                 = var.sku
  admin_enabled       = var.admin_enabled

  # Public endpoint posture
  public_network_access_enabled = var.public_network_access_enabled

  # Public firewall on ACR endpoint: default deny, allow only listed IPs
  network_rule_set {
    default_action = "Deny"

    ip_rule = [
      for cidr in var.allowed_ip_cidrs : {
        action   = "Allow"
        ip_range = cidr
      }
    ]
  }

  tags = var.tags
}
