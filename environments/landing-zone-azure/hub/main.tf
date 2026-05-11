# ──────────────────────────────────────────────────────────────────────────────
# Resource Group 
# ──────────────────────────────────────────────────────────────────────────────
module "rg" {
  source   = "../../../modules/core/resource-group"
  name     = var.rg_name
  location = var.location
  tags     = var.tags
}

module "rg_saga" {
  count    = var.saga_rg_name != null ? 1 : 0
  source   = "../../../modules/core/resource-group"
  name     = var.saga_rg_name
  location = var.location
  tags     = var.tags
}

# ──────────────────────────────────────────────────────────────────────────────
# Saga RG — Constrained RBAC Administrator for the WebApp pipeline SP
#   - Scoped to rg-esb-saga-dev only
#   - SP can only ASSIGN roles in the allowlist (ABAC condition on write action)
#   - Delete-side not constrained (by design — see commit history)
# ──────────────────────────────────────────────────────────────────────────────
locals {
  saga_rbac_admin_each = (
    var.saga_rg_name != null &&
    var.saga_webapp_sp_object_id != null &&
    length(var.saga_rbac_admin_allowed_role_ids) > 0
  ) ? { rbac = {} } : {}

  saga_rbac_admin_condition = <<-EOT
    (
      !(ActionMatches{'Microsoft.Authorization/roleAssignments/write'})
    )
    OR
    (
      @Request[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {${join(", ", var.saga_rbac_admin_allowed_role_ids)}}
    )
  EOT
}

module "saga_rbac_admin" {
  source               = "../../../modules/identity/role-assignment"
  for_each             = local.saga_rbac_admin_each
  scope                = module.rg_saga[0].id
  role_definition_name = "Role Based Access Control Administrator"
  principal_object_id  = var.saga_webapp_sp_object_id
  condition            = local.saga_rbac_admin_condition
  condition_version    = "2.0"
  description          = "Constrained RBAC Admin for Saga WebApp SP - limited role assignments only."
}

# ──────────────────────────────────────────────────────────────────────────────
# Key Vault
# ──────────────────────────────────────────────────────────────────────────────
module "kv" {
  source              = "../../../modules/core/key-vault"
  name                = var.kv_name
  location            = var.location
  resource_group_name = module.rg.name
  tenant_id           = var.tenant_id
  sku_name            = "standard"

  # Security posture
  enable_rbac_authorization  = var.enable_kv_rbac
  purge_protection_enabled   = var.purge_protection_enabled
  soft_delete_retention_days = var.soft_delete_retention_days

  # Network posture (you currently allow public access)
  public_network_access_enabled = var.kv_public_network_access_enabled

  tags = var.tags
}

# Grant the pipeline MI read access to KV secrets so the ADO Library variable
# group can link secrets from this vault. Read-only is sufficient at runtime;
# secret creation/rotation is performed manually via az CLI by an operator.
module "kv_pipeline_secrets_user" {
  source               = "../../../modules/identity/role-assignment"
  scope                = module.kv.id
  role_definition_name = "Key Vault Secrets User"
  principal_object_id  = var.ado_sp_object_id
  description          = "ADO pipeline MI - read KV secrets for variable group link"
}

# ──────────────────────────────────────────────────────────────────────────────
# Terraform State Storage Hardening
#   - Disables shared-key authentication on tfstatestgaccdev001 so that only
#     Entra principals with data-plane RBAC (Storage Blob Data Contributor)
#     can read/write state blobs.
#   - Idempotent: setting allowSharedKeyAccess = false repeatedly is a no-op.
#   - Prerequisite: the pipeline MI must hold "Storage Blob Data Contributor"
#     on tfstatestgaccdev001 (granted manually as a bootstrap step), and
#     backend-*.conf must set `use_azuread_auth = true`. See README → Bootstrap.
# ──────────────────────────────────────────────────────────────────────────────
data "azurerm_storage_account" "tfstate" {
  name                = "tfstatestgaccdev001"
  resource_group_name = "tfstate-rg-azu-dev"
}

resource "azapi_update_resource" "tfstate_disable_shared_keys" {
  type        = "Microsoft.Storage/storageAccounts@2023-01-01"
  resource_id = data.azurerm_storage_account.tfstate.id

  body = {
    properties = {
      allowSharedKeyAccess = false
    }
  }
}

# ──────────────────────────────────────────────────────────────────────────────
# Network: Vnet + Subnet + NSG
# ──────────────────────────────────────────────────────────────────────────────
module "network" {
  source                       = "../../../modules/core/network"
  vnet_name                    = var.vnet_name
  vnet_address_space           = var.vnet_address_space
  subnets                      = var.subnets
  allowed_gbc_source_cidrs     = var.allowed_gbc_source_cidrs
  location                     = var.location
  resource_group_name          = module.rg.name
  tags                         = var.tags
  gcp_address_space            = var.gcp_address_space
  webapp_subnet_names          = var.webapp_subnet_names
  aca_subnet_names             = var.aca_subnet_names
  aci_subnet_map               = var.aci_subnet_map
  vm_subnet_name               = var.vm_subnet_name
  appgw_subnet_name            = var.appgw_subnet_name
  appgw_pl_subnet_name         = var.appgw_pl_subnet_name
  dns_inbound_subnet_names     = var.dns_inbound_subnet_names
  restricted_environment_cidrs = var.restricted_environment_cidrs
  projects_blocking_gcp        = var.projects_blocking_gcp
  company_network_cidrs        = var.local_gateway_address_space_asa
}

# ──────────────────────────────────────────────────────────────────────────────
# Flag for enabling resources
# ──────────────────────────────────────────────────────────────────────────────
locals {
  # Read flags from variables (defaults handled in variables.tf or here via try)
  enable_vm            = try(var.enable_windows_vm, false)
  enable_vm_nsg        = try(var.enable_vm_nsg, true)
  enable_vpn_gateway   = try(var.enable_vpn_gateway, false)
  enable_snowflake_pep = try(var.enable_snowflake_pep, false)
  enable_dns_resolver  = try(var.enable_dns_resolver, false)
  enable_appgw         = try(var.enable_appgw, false)

  vm_each          = local.enable_vm ? { vm = {} } : {}
  vm_nsg_each      = (local.enable_vm && local.enable_vm_nsg) ? { nsg = {} } : {}
  vpn_gateway_each = local.enable_vpn_gateway ? { gw = {} } : {}

  # GCP IPsec Tunnel
  gcp_lng1_each = (
    try(var.enable_gcp_vpn_tunnel, false) &&
    try(var.local_network_gateway_name_gcp_1, null) != null &&
    try(var.local_gateway_address_gcp_1, null) != null &&
    try(var.local_gateway_address_space_gcp, null) != null
  ) ? { lng1 = {} } : {}
  gcp_lng2_each = (
    try(var.enable_gcp_vpn_tunnel, false) &&
    try(var.local_network_gateway_name_gcp_2, null) != null &&
    try(var.local_gateway_address_gcp_2, null) != null &&
    try(var.local_gateway_address_space_gcp, null) != null
  ) ? { lng2 = {} } : {}
  gcp_vpn1_each = (
    try(var.enable_gcp_vpn_tunnel, false) &&
    local.enable_vpn_gateway &&
    length(local.gcp_lng1_each) > 0 &&
    try(var.vpn_connection_name_gcp_1, null) != null &&
    try(var.vpn_shared_key_gcp_1, null) != null
  ) ? { vpn1 = {} } : {}
  gcp_vpn2_each = (
    try(var.enable_gcp_vpn_tunnel, false) &&
    local.enable_vpn_gateway &&
    length(local.gcp_lng2_each) > 0 &&
    try(var.vpn_connection_name_gcp_2, null) != null &&
    try(var.vpn_shared_key_gcp_2, null) != null
  ) ? { vpn2 = {} } : {}

  # ASA IPsec Tunnel
  asa_lng_each = (
    try(var.enable_asa_vpn_tunnel, false) &&
    try(var.local_network_gateway_name_asa, null) != null &&
    try(var.local_gateway_address_asa, null) != null &&
    try(var.local_gateway_address_space_asa, null) != null
  ) ? { asa = {} } : {}
  asa_vpn_each = (
    try(var.enable_asa_vpn_tunnel, false) &&
    local.enable_vpn_gateway &&
    length(local.asa_lng_each) > 0 &&
    try(var.vpn_connection_name_asa, null) != null &&
    try(var.vpn_shared_key_asa, null) != null
  ) ? { asa_conn = {} } : {}

  # ACR 
  enable_acr = try(var.enable_acr, false)
  acr_each   = local.enable_acr ? { "acr" = {} } : {}

  # App Service Plan
  enable_app_service_plan = try(var.enable_app_service_plan, false)
  app_service_plan_each   = local.enable_app_service_plan ? { asp = {} } : {}

  snowflake_pep_each = local.enable_snowflake_pep ? { pep = {} } : {}

  dns_resolver_each = (local.enable_dns_resolver && length(var.dns_inbound_subnet_names) > 0) ? { "resolver" = {} } : {}

  appgw_each = local.enable_appgw ? { "proxy" = {} } : {}
}

# ──────────────────────────────────────────────────────────────────────────────
# Windows VM (Including public IP for RDP Testing)
# ──────────────────────────────────────────────────────────────────────────────
module "win_vm_test" {
  source              = "../../../modules/core/compute/windows-vm"
  for_each            = local.vm_each
  name                = var.vm_name
  location            = var.location
  resource_group_name = module.rg.name
  subnet_id           = module.network.subnet_ids[var.vm_subnet_name]

  admin_username = var.vm_admin_username
  admin_password = var.vm_admin_password

  vm_size              = "Standard_B2s"
  enable_public_ip     = false
  public_ip_sku        = "Standard"
  public_ip_allocation = "Static"
  os_disk_size_gb      = var.os_disk_size_gb

  tags = var.tags
}
module "vm_nsg" {
  source                   = "../../../modules/core/network-security-group"
  for_each                 = local.vm_nsg_each
  nsg_name                 = "${var.vm_name}-nsg"
  location                 = var.location
  resource_group_name      = module.rg.name
  tags                     = var.tags
  allowed_gbc_source_cidrs = var.allowed_gbc_source_cidrs
  rdp_port                 = 3389
  nic_id                   = module.win_vm_test["vm"].nic_id
}
# ──────────────────────────────────────────────────────────────────────────────
# Virtual Network Gateway (To GCP and ASA)
# ──────────────────────────────────────────────────────────────────────────────
module "vpn_gateway" {
  source              = "../../../modules/core/vpn-gateway"
  for_each            = local.vpn_gateway_each
  name                = var.vpn_gateway_name
  location            = var.location
  resource_group_name = module.rg.name
  gateway_subnet_id   = module.network.subnet_ids["GatewaySubnet"]
  bgp_asn             = var.vpn_gateway_bgp_asn
  apipa_addresses     = var.apipa_addresses
  tags                = var.tags
}
module "gcp_local_network_gateway_1" {
  source              = "../../../modules/core/local-network-gateway"
  for_each            = local.gcp_lng1_each
  name                = var.local_network_gateway_name_gcp_1
  location            = var.location
  resource_group_name = module.rg.name
  gateway_address     = var.local_gateway_address_gcp_1
  address_space       = var.local_gateway_address_space_gcp
  bgp_asn             = var.local_gateway_bgp_asn_gcp
  bgp_peer_ip         = var.local_gateway_bgp_peer_ip_gcp_1
  tags                = var.tags
}
module "gcp_local_network_gateway_2" {
  source              = "../../../modules/core/local-network-gateway"
  for_each            = local.gcp_lng2_each
  name                = var.local_network_gateway_name_gcp_2
  location            = var.location
  resource_group_name = module.rg.name
  gateway_address     = var.local_gateway_address_gcp_2
  address_space       = var.local_gateway_address_space_gcp
  bgp_asn             = var.local_gateway_bgp_asn_gcp
  bgp_peer_ip         = var.local_gateway_bgp_peer_ip_gcp_2
  tags                = var.tags
}
module "gcp_vpn_connection_1" {
  source                   = "../../../modules/core/vpn-connection"
  for_each                 = local.gcp_vpn1_each
  name                     = var.vpn_connection_name_gcp_1
  location                 = var.location
  resource_group_name      = module.rg.name
  vpn_gateway_id           = module.vpn_gateway["gw"].id
  local_network_gateway_id = module.gcp_local_network_gateway_1["lng1"].id
  shared_key               = var.vpn_shared_key_gcp_1
  bgp_enabled              = true
  tags                     = var.tags
}
module "gcp_vpn_connection_2" {
  source                   = "../../../modules/core/vpn-connection"
  for_each                 = local.gcp_vpn2_each
  name                     = var.vpn_connection_name_gcp_2
  location                 = var.location
  resource_group_name      = module.rg.name
  vpn_gateway_id           = module.vpn_gateway["gw"].id
  local_network_gateway_id = module.gcp_local_network_gateway_2["lng2"].id
  shared_key               = var.vpn_shared_key_gcp_2
  bgp_enabled              = true
  tags                     = var.tags
}
module "asa_local_network_gateway" {
  source              = "../../../modules/core/local-network-gateway"
  for_each            = local.asa_lng_each
  name                = var.local_network_gateway_name_asa
  location            = var.location
  resource_group_name = module.rg.name
  gateway_address     = var.local_gateway_address_asa
  address_space       = var.local_gateway_address_space_asa
  bgp_asn             = var.local_gateway_bgp_asn_asa
  bgp_peer_ip         = var.local_gateway_bgp_peer_ip_asa
  tags                = var.tags
}
resource "azurerm_virtual_network_gateway_connection" "asa_conn" {
  for_each                   = local.asa_vpn_each
  name                       = var.vpn_connection_name_asa
  location                   = var.location
  resource_group_name        = module.rg.name
  virtual_network_gateway_id = module.vpn_gateway["gw"].id
  local_network_gateway_id   = module.asa_local_network_gateway["asa"].id
  type                       = "IPsec"
  shared_key                 = var.vpn_shared_key_asa
  bgp_enabled                = false
  dpd_timeout_seconds        = 45
  tags                       = var.tags
  ipsec_policy {
    ike_encryption   = "AES256"
    ike_integrity    = "SHA256"
    dh_group         = "ECP256"
    ipsec_encryption = "AES256"
    ipsec_integrity  = "SHA256"
    pfs_group        = "ECP256"
    sa_lifetime      = 86400
    sa_datasize      = 1843200
  }
  use_policy_based_traffic_selectors = true
  traffic_selector_policy {
    local_address_cidrs  = ["10.20.0.0/24", "10.21.0.0/16"]
    remote_address_cidrs = ["172.16.10.0/24", "10.1.0.0/23"]
  }
}

# ──────────────────────────────────────────────────────────────────────────────
# Private DNS
# ──────────────────────────────────────────────────────────────────────────────
module "private_dns" {
  source              = "../../../modules/core/private-dns"
  zone_name           = var.zone_name
  records             = var.records
  resource_group_name = module.rg.name
  vnet_id             = module.network.vnet_id
  tags                = var.tags
}

# ──────────────────────────────────────────────────────────────────────────────
# ACR
# ──────────────────────────────────────────────────────────────────────────────
module "acr" {
  source                        = "../../../modules/core/container-registry"
  for_each                      = local.acr_each
  name                          = var.acr_name
  location                      = var.location
  resource_group                = module.rg.name
  sku                           = "Premium"
  admin_enabled                 = false
  public_network_access_enabled = var.acr_public_network_access_enabled
  allowed_ip_cidrs              = var.acr_allowed_ip_cidrs
  tags                          = var.tags
}

# ──────────────────────────────────────────────────────────────────────────────
# WebApp Service Plan
# ──────────────────────────────────────────────────────────────────────────────
resource "azurerm_service_plan" "linux_plans" {
  # The fix is on this line right here:
  for_each            = local.enable_app_service_plan ? var.app_service_plans : {}
  name                = each.key
  location            = var.location
  resource_group_name = module.rg.name
  os_type             = "Linux"
  sku_name            = each.value.sku
  tags = merge(
    var.tags,
    try({ project_id = each.value.project_id }, {}),
    try({ costcenter = each.value.costcenter }, {})
  )
}

# ──────────────────────────────────────────────────────────────────────────────
# Log Analytics Workspaces
# ──────────────────────────────────────────────────────────────────────────────
module "log_analytics" {
  source              = "../../../modules/core/log-analytics"
  for_each            = var.log_analytics_workspaces
  name                = each.key
  location            = var.location
  resource_group_name = module.rg.name
  sku                 = each.value.sku
  retention_in_days   = each.value.retention_in_days
  tags = merge(
    var.tags,
    try({ project_id = each.value.project_id }, {}),
    try({ costcenter = each.value.costcenter }, {})
  )
}

# ──────────────────────────────────────────────────────────────────────────────
# Diagnostic Settings: ACR
# ──────────────────────────────────────────────────────────────────────────────
resource "azurerm_monitor_diagnostic_setting" "acr_diag" {
  for_each                   = local.acr_each
  name                       = "${var.acr_name}-diag"
  target_resource_id         = module.acr[each.key].id
  log_analytics_workspace_id = module.log_analytics[var.infra_log_analytics_key].id
  # Track who pushes/pulls images
  enabled_log {
    category = "ContainerRegistryRepositoryEvents"
  }
  # Track authentication attempts
  enabled_log {
    category = "ContainerRegistryLoginEvents"
  }
  enabled_metric {
    category = "AllMetrics"
  }
}

# ──────────────────────────────────────────────────────────────────────────────
# Diagnostic Settings: App Service Plans
# ──────────────────────────────────────────────────────────────────────────────
resource "azurerm_monitor_diagnostic_setting" "asp_diag" {
  for_each                   = local.enable_app_service_plan ? var.app_service_plans : {}
  name                       = "${each.key}-diag"
  target_resource_id         = azurerm_service_plan.linux_plans[each.key].id
  log_analytics_workspace_id = module.log_analytics[each.value.log_workspace_key].id

  # ASPs only generate metrics, no application logs
  enabled_metric {
    category = "AllMetrics"
  }
}
# ──────────────────────────────────────────────────────────────────────────────
# Diagnostic Settings: Key Vault
# ──────────────────────────────────────────────────────────────────────────────
resource "azurerm_monitor_diagnostic_setting" "kv_diag" {
  name                       = "${var.kv_name}-diag"
  target_resource_id         = module.kv.id
  log_analytics_workspace_id = module.log_analytics[var.infra_log_analytics_key].id

  # Logs every authentication and secret retrieval attempt
  enabled_log {
    category = "AuditEvent"
  }
  enabled_metric {
    category = "AllMetrics"
  }
}

# ──────────────────────────────────────────────────────────────────────────────
# Snowflake Private Endpoint
# ──────────────────────────────────────────────────────────────────────────────
module "snowflake_private_endpoint" {
  source   = "../../../modules/core/private-endpoint"
  for_each = local.snowflake_pep_each

  name                              = var.snowflake_pep_name
  location                          = var.location
  resource_group_name               = module.rg.name
  subnet_id                         = module.network.subnet_ids[var.snowflake_pep_subnet_name]
  private_connection_resource_alias = var.snowflake_pls_alias
  request_message                   = "Snowflake Private Link connection for Dev environment"
  tags                              = var.tags
}

# ──────────────────────────────────────────────────────────────────────────────
# Snowflake Private DNS Zones
# ──────────────────────────────────────────────────────────────────────────────
locals {
  # Dynamically pull the IP address assigned to the new Snowflake Private Endpoint
  snowflake_pep_ip = module.snowflake_private_endpoint["pep"].private_ip_address
}

module "private_dns_snowflake_computing" {
  source   = "../../../modules/core/private-dns"
  for_each = local.snowflake_pep_each

  zone_name           = "privatelink.snowflakecomputing.com"
  resource_group_name = module.rg.name
  vnet_id             = module.network.vnet_id
  tags                = var.tags

  records = {
    "generalbank.canada-central"           = { ips = [local.snowflake_pep_ip], ttl = 300 }
    "ocsp.generalbank.canada-central"      = { ips = [local.snowflake_pep_ip], ttl = 300 }
    "generalbank-primary"                  = { ips = [local.snowflake_pep_ip], ttl = 300 }
    "ocsp.generalbank-primary"             = { ips = [local.snowflake_pep_ip], ttl = 300 }
    "app.canada-central"                   = { ips = [local.snowflake_pep_ip], ttl = 300 }
    "app-generalbank-primary"              = { ips = [local.snowflake_pep_ip], ttl = 300 }
    "generalbank-primary.registry"         = { ips = [local.snowflake_pep_ip], ttl = 300 }
    "sfc-endpoint-login.yyzzmy"            = { ips = [local.snowflake_pep_ip], ttl = 300 }
    "generalbank-primary.openflow.yyzzmy"  = { ips = [local.snowflake_pep_ip], ttl = 300 }
    "generalbank-primary.telemetry.yyzzmy" = { ips = [local.snowflake_pep_ip], ttl = 300 }
    "*.snowpark.yyzzmy"                    = { ips = [local.snowflake_pep_ip], ttl = 300 }
  }
}

module "private_dns_snowflake_app" {
  source   = "../../../modules/core/private-dns"
  for_each = local.snowflake_pep_each

  zone_name           = "privatelink.snowflake.app"
  resource_group_name = module.rg.name
  vnet_id             = module.network.vnet_id
  tags                = var.tags

  records = {
    "*.yyzzmy"                                  = { ips = [local.snowflake_pep_ip], ttl = 300 }
    "*.generalbank-primary.canadacentral.azure" = { ips = [local.snowflake_pep_ip], ttl = 300 }
  }
}

# ──────────────────────────────────────────────────────────────────────────────
# Azure DNS Private Resolver
# ──────────────────────────────────────────────────────────────────────────────
module "dns_resolver" {
  source   = "../../../modules/core/dns-resolver"
  for_each = local.dns_resolver_each

  name                = "dnspr-${var.vnet_name}"
  location            = var.location
  resource_group_name = module.rg.name
  virtual_network_id  = module.network.vnet_id

  # Grabs the actual Subnet ID dynamically from your Network module output
  inbound_subnet_id = module.network.subnet_ids[var.dns_inbound_subnet_names[0]]

  tags = var.tags
}

# ──────────────────────────────────────────────────────────────────────────────
# Application Gateway L4 Proxy
# ──────────────────────────────────────────────────────────────────────────────
module "snowflake_appgw" {
  source   = "../../../modules/core/application-gateway-tcp"
  for_each = local.appgw_each

  name                = var.appgw_name
  location            = var.location
  resource_group_name = module.rg.name

  appgw_subnet_id        = module.network.subnet_ids[var.appgw_subnet_name]
  private_link_subnet_id = module.network.subnet_ids[var.appgw_pl_subnet_name]
  backend_fqdns          = var.appgw_backend_fqdns
  ports                  = var.appgw_ports
  private_ip_address     = var.appgw_private_ip
  tags = merge(
    var.tags,
    try({ project_id = var.appgw_project_id }, {}),
    try({ costcenter = var.appgw_costcenter }, {})
  )
}

resource "azurerm_monitor_diagnostic_setting" "appgw_diag" {
  for_each                   = local.appgw_each
  name                       = "${var.appgw_name}-diag"
  target_resource_id         = module.snowflake_appgw[each.key].id
  log_analytics_workspace_id = module.log_analytics[var.infra_log_analytics_key].id
  enabled_log {
    category_group = "allLogs"
  }
  enabled_metric {
    category = "AllMetrics"
  }
}

# ──────────────────────────────────────────────────────────────────────────────
# Monitoring: Connect to Global Action Group & Add AppGW Alerts
# ──────────────────────────────────────────────────────────────────────────────

# 1. Look up the existing Action Group created by your shared-monitoring pipeline
data "azurerm_monitor_action_group" "global" {
  name                = "ag-landingzone-global"
  resource_group_name = "rg-global-monitoring-cc"
}

# 2. Alert if the App Gateway cannot reach the Kafka Proxy (ACI)
resource "azurerm_monitor_metric_alert" "appgw_unhealthy_backend" {
  for_each            = local.appgw_each # Only creates if enable_appgw is true
  name                = "alert-${var.appgw_name}-unhealthy-backend"
  resource_group_name = module.rg.name
  scopes              = [module.snowflake_appgw[each.key].id]
  description         = "Triggers if the App Gateway finds the Kafka Proxy (ACI) unhealthy via TCP probes."
  severity            = 1 # Critical
  frequency           = "PT1M"
  window_size         = "PT1M"

  criteria {
    metric_namespace = "Microsoft.Network/applicationGateways"
    metric_name      = "UnhealthyHostCount"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 0
  }

  action {
    action_group_id = data.azurerm_monitor_action_group.global.id
  }

  tags = var.tags
}

# ──────────────────────────────────────────────────────────────────────────────
# Shared Storage Private DNS Zones (For App Repositories to consume)
# ──────────────────────────────────────────────────────────────────────────────
module "private_dns_storage" {
  source = "../../../modules/core/private-dns"
  for_each = toset([
    "privatelink.blob.core.windows.net",
    "privatelink.queue.core.windows.net",
    "privatelink.table.core.windows.net"
  ])

  zone_name           = each.key
  resource_group_name = module.rg.name
  vnet_id             = module.network.vnet_id
  records             = {} # Kept empty. The App repo will inject A-records here dynamically.
  tags                = var.tags
}

# ──────────────────────────────────────────────────────────────────────────────
# Helpful Outputs
# ──────────────────────────────────────────────────────────────────────────────
output "key_vault_name" { value = module.kv.name }
output "key_vault_uri" { value = module.kv.vault_uri }
output "resource_group" { value = module.rg.name }
output "saga_resource_group_name" { value = try(module.rg_saga[0].name, null) }
output "saga_resource_group_id" { value = try(module.rg_saga[0].id, null) }
output "vnet_id" { value = module.network.vnet_id }
output "subnet_ids" { value = module.network.subnet_ids }
output "base_nsg_id" { value = module.network.base_nsg_id }
output "vm_nsg_id" { value = module.network.vm_nsg_id }
output "aca_nsg_ids" { value = module.network.aca_nsg_ids }
output "vnet_name" { value = module.network.vnet_name }
output "subnet_names" { value = module.network.subnet_names }
output "test_vm_public_ip" { value = try(module.win_vm_test["vm"].public_ip, null) }
output "gateway_subnet_id" { value = module.network.subnet_ids["GatewaySubnet"] }
output "vpn_gateway_id" { value = try(module.vpn_gateway["gw"].id, null) }
output "gcp_vpn_connection_1_id" { value = try(module.gcp_vpn_connection_1["vpn1"].id, null) }
output "gcp_vpn_connection_2_id" { value = try(module.gcp_vpn_connection_2["vpn2"].id, null) }
output "asa_vpn_connection_id" { value = try(azurerm_virtual_network_gateway_connection.asa_conn["asa_conn"].id, null) }
output "acr_login_server" { value = try(module.acr["acr"].login_server, null) }
output "acr_name" { value = try(module.acr["acr"].name, null) }
output "acr_id" { value = try(module.acr["acr"].id, null) }
output "app_service_plan_ids" {
  value = { for k, v in azurerm_service_plan.linux_plans : k => v.id }
}
output "log_analytics_workspace_ids" {
  description = "Map of Log Analytics Workspace IDs."
  value       = { for k, v in module.log_analytics : k => v.id }
}
output "snowflake_private_ip" { value = try(module.snowflake_private_endpoint["pep"].private_ip_address, null) }
output "dns_inbound_endpoint_ip" {
  description = "The IP Address of the DNS Private Resolver Inbound Endpoint."
  value       = try(module.dns_resolver["resolver"].inbound_endpoint_ip, null)
}
output "appgw_resource_id" {
  value = try(module.snowflake_appgw["proxy"].id, null)
}
output "private_dns_zone_ids" {
  description = "Map of Storage Private DNS Zone names to their Resource IDs"
  value = {
    for k, m in module.private_dns_storage : k => m.id
  }
}
