output "id" {
  description = "ID of the activity log alert."
  value       = azurerm_monitor_activity_log_alert.this.id
}

output "name" {
  description = "Name of the activity log alert."
  value       = azurerm_monitor_activity_log_alert.this.name
}
