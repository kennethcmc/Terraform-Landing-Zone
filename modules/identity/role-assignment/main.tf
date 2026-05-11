resource "azurerm_role_assignment" "this" {
  scope = var.scope

  # You can provide either role_definition_id OR role_definition_name.
  # If both are set, role_definition_id takes precedence.
  role_definition_id   = var.role_definition_id
  role_definition_name = var.role_definition_id == null ? var.role_definition_name : null

  principal_id   = var.principal_object_id
  principal_type = var.principal_type

  # Helpful for CI with service principals (avoids transient AAD lookup issues)
  skip_service_principal_aad_check = var.skip_service_principal_aad_check

  # Optional fields
  delegated_managed_identity_resource_id = var.delegated_managed_identity_resource_id
  condition                              = var.condition
  condition_version                      = var.condition_version
  description                            = var.description

  # Timeouts can help in large tenants
  timeouts {
    create = var.timeout_create
    read   = var.timeout_read
    delete = var.timeout_delete
  }
}
