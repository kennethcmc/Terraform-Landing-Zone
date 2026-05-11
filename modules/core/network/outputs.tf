output "vnet_id" {
  description = "ID of the Virtual Network."
  value       = azurerm_virtual_network.this.id
}

output "vnet_name" {
  description = "Name of the Virtual Network."
  value       = azurerm_virtual_network.this.name
}

output "subnet_ids" {
  description = "Map of subnet names to their IDs."
  value       = { for k, v in azurerm_subnet.subnets : k => v.id }
}

output "subnet_names" {
  description = "List of subnet names."
  value       = keys(azurerm_subnet.subnets)
}

output "base_nsg_id" {
  description = "ID of the Base Network Security Group (used for WebApps and PrivateLink)."
  value       = azurerm_network_security_group.base_nsg.id
}

output "vm_nsg_id" {
  description = "ID of the VM/Jumpbox Network Security Group."
  # We use try() because the VM NSG is conditional (count = 1 or 0)
  value       = try(azurerm_network_security_group.vm_nsg[0].id, null)
}

output "aca_nsg_ids" {
  description = "Map of ACA project names to their specific NSG IDs."
  value       = { for k, v in azurerm_network_security_group.aca_nsg : k => v.id }
}
