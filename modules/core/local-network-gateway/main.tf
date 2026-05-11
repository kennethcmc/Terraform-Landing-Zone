resource "azurerm_local_network_gateway" "this" {
  name                = var.name
  location            = var.location
  resource_group_name = var.resource_group_name
  gateway_address     = var.gateway_address
  address_space       = var.address_space
  tags                = var.tags

  dynamic "bgp_settings" {
    for_each = (var.bgp_asn != null && var.bgp_peer_ip != null) ? [1] : []
    content {
      asn                 = var.bgp_asn
      bgp_peering_address = var.bgp_peer_ip
    }
  }
}
