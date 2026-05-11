resource "azurerm_virtual_network_gateway_connection" "this" {
  name                       = var.name
  location                   = var.location
  resource_group_name        = var.resource_group_name
  type                       = "IPsec"
  virtual_network_gateway_id = var.vpn_gateway_id
  local_network_gateway_id   = var.local_network_gateway_id
  shared_key                 = var.shared_key
  bgp_enabled                = var.bgp_enabled
  tags                       = var.tags
}
