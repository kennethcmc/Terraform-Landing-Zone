resource "azurerm_private_endpoint" "this" {
  name                = var.name
  location            = var.location
  resource_group_name = var.resource_group_name
  subnet_id           = var.subnet_id
  tags                = var.tags

  private_service_connection {
    name                              = "${var.name}-connection"
    private_connection_resource_alias = var.private_connection_resource_alias
    is_manual_connection              = true
    request_message                   = var.request_message
  }
}
