output "dns_zone_name" {
  value = azurerm_private_dns_zone.this.name
}

output "a_record_fqdns" {
  description = "Map of record key -> FQDN"
  value = {
    for k, r in azurerm_private_dns_a_record.record :
    k => "${r.name}.${azurerm_private_dns_zone.this.name}"
  }
}

output "id" {
  description = "The Azure Resource ID of the Private DNS Zone"
  value       = azurerm_private_dns_zone.this.id
}
