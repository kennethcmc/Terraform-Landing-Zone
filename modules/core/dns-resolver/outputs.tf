output "id" {
  description = "The ID of the DNS Private Resolver."
  value       = azurerm_private_dns_resolver.this.id
}

output "inbound_endpoint_ip" {
  description = "The dynamically assigned private IP of the inbound endpoint."
  # We use a splat/index here to safely pull the IP out of the block
  value       = try(azurerm_private_dns_resolver_inbound_endpoint.this.ip_configurations[0].private_ip_address, null)
}
