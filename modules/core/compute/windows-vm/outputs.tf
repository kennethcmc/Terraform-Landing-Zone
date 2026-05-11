output "vm_id" {
  value = azurerm_windows_virtual_machine.vm.id
}

output "nic_id" {
  value = azurerm_network_interface.nic.id
}

output "private_ip" {
  value = azurerm_network_interface.nic.ip_configuration[0].private_ip_address
}

output "public_ip" {
  value = var.enable_public_ip ? azurerm_public_ip.pip[0].ip_address : null
}

output "admin_username" {
  value = azurerm_windows_virtual_machine.vm.admin_username
}
