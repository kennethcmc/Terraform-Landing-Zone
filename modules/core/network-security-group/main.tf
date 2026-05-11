resource "azurerm_network_security_group" "this" {
  name                = var.nsg_name
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags
}

locals {
  ip_rules = { for idx, ip in var.allowed_gbc_source_cidrs : idx => ip }
}

resource "azurerm_network_security_rule" "rdp_allow" {
  for_each                    = local.ip_rules
  name                        = "rdp-allow-${replace(each.value, "/", "_")}"
  priority                    = 100 + each.key
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "Tcp"
  source_port_range           = "*"
  destination_port_range      = tostring(var.rdp_port)
  source_address_prefix       = each.value
  destination_address_prefix  = "*"
  resource_group_name         = var.resource_group_name
  network_security_group_name = azurerm_network_security_group.this.name
}

resource "azurerm_network_interface_security_group_association" "assoc" {
  network_interface_id      = var.nic_id
  network_security_group_id = azurerm_network_security_group.this.id
}
