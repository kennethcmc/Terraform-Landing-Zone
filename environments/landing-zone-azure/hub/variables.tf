variable "enable_windows_vm" {
  type        = bool
  description = "Enable Windows VM component."
  default     = false
}
variable "enable_vpn_gateway" {
  type        = bool
  description = "Enable VPN Gateway deployment."
  default     = false
}
variable "enable_gcp_vpn_tunnel" {
  type        = bool
  description = "Enable GCP VPN tunnel."
  default     = false
}
variable "enable_asa_vpn_tunnel" {
  type        = bool
  description = "Enable ASA VPN tunnel."
  default     = false
}
variable "enable_acr" {
  type    = bool
  default = false
}
variable "enable_web_app" {
  type    = bool
  default = false
}
variable "enable_dns_resolver" {
  type        = bool
  description = "Enable Azure DNS Private Resolver deployment."
  default     = false
}

variable "subscription_id" { type = string }
variable "location" { type = string }
variable "rg_name" { type = string }
variable "saga_rg_name" {
  type        = string
  description = "Optional secondary RG for the CoreBanking Saga project. Leave null to skip creation."
  default     = null
}
variable "saga_webapp_sp_object_id" {
  type        = string
  description = "Service Principal Object ID (not App ID) that receives constrained RBAC Admin on rg-esb-saga-dev. Leave null to skip the role assignment."
  default     = null
}
variable "saga_rbac_admin_allowed_role_ids" {
  type        = list(string)
  description = "Role definition GUIDs the Saga SP may assign on rg-esb-saga-dev. Verify each GUID maps to an intended role before applying."
  default     = []
}
variable "kv_name" { type = string }
variable "tenant_id" { type = string }
variable "vnet_name" { type = string }
variable "vnet_address_space" { type = list(string) }
variable "subnets" {
  description = "Map of subnet names to address prefixes."
  type        = map(list(string))
}
variable "webapp_subnet_names" {
  description = "List of WebApp subnets"
  type        = list(string)
}
variable "aca_subnet_names" {
  description = "List of ACA/Backend subnets"
  type        = list(string)
}
variable "aci_subnet_map" {
  description = "Map of ACI subnet names to their parent ACA subnet (shares that project's NSG and Route Table)."
  type        = map(string)
  default     = {}
}
variable "vm_subnet_name" {
  description = "Name of the subnet where the VM will be deployed."
  type        = string
}
variable "dns_inbound_subnet_names" {
  description = "List of DNS Inbound subnets"
  type        = list(string)
  default     = []
}
variable "restricted_environment_cidrs" {
  description = "List of global environment CIDRs (like UAT/Prod) to always block via Route Tables"
  type        = list(string)
  default     = []
}

variable "projects_blocking_gcp" {
  description = "List of ACA subnet names that should NOT have access to GCP via Route Tables"
  type        = list(string)
  default     = []
}
variable "allowed_gbc_source_cidrs" {
  description = "List of source IPs/CIDRs allowed for SSH and RDP."
  type        = list(string)
  default     = []
}
variable "gcp_address_space" {
  type = string
}
variable "vm_name" {
  type        = string
  description = "Name of the Windows VM"
  default     = null
  nullable    = true
}
variable "vm_admin_username" {
  type        = string
  description = "Admin username for Windows VM"
  default     = null
  nullable    = true
}
variable "vm_admin_password" {
  type        = string
  description = "Admin password for Windows VM"
  sensitive   = true
  default     = null
  nullable    = true
}
variable "enable_vm_nsg" {
  type        = bool
  description = "Whether to create a dedicated NSG for the Windows VM"
  default     = true
}
variable "vm_nsg_name" {
  type        = string
  description = "Name of the NSG for the Windows VM"
  default     = null
  nullable    = true
}
variable "rdp_port" {
  type        = number
  description = "Port for RDP access"
  default     = 3389
}
variable "os_disk_size_gb" {
  type        = number
  description = "OS disk size in GB for the Windows VM (>= image default)"
  default     = 127
}
# VPN Gateway
variable "vpn_gateway_name" {
  type     = string
  default  = null
  nullable = true
}
variable "vpn_gateway_bgp_asn" {
  type     = number
  default  = null
  nullable = true
}
variable "apipa_addresses" {
  type     = list(string)
  default  = null
  nullable = true
}
# Local Network Gateway (GCP)
variable "local_network_gateway_name_gcp_1" {
  type     = string
  default  = null
  nullable = true
}
variable "local_gateway_address_gcp_1" {
  type     = string
  default  = null
  nullable = true
}
variable "local_gateway_bgp_peer_ip_gcp_1" {
  type     = string
  default  = null
  nullable = true
}
variable "vpn_shared_key_gcp_1" {
  type     = string
  default  = null
  nullable = true
}
variable "local_network_gateway_name_gcp_2" {
  type     = string
  default  = null
  nullable = true
}
variable "local_gateway_address_gcp_2" {
  type     = string
  default  = null
  nullable = true
}
variable "local_gateway_bgp_peer_ip_gcp_2" {
  type     = string
  default  = null
  nullable = true
}
variable "vpn_shared_key_gcp_2" {
  type     = string
  default  = null
  nullable = true
}
variable "local_gateway_address_space_gcp" {
  type     = list(string)
  default  = null
  nullable = true
}
variable "local_gateway_bgp_asn_gcp" {
  type     = number
  default  = null
  nullable = true
}
# VPN Connection
variable "vpn_connection_name_gcp_1" {
  type     = string
  default  = null
  nullable = true
}
variable "vpn_connection_name_gcp_2" {
  type     = string
  default  = null
  nullable = true
}
# Local Network Gateway (ASA)
variable "local_network_gateway_name_asa" {
  type     = string
  default  = null
  nullable = true
}
variable "local_gateway_address_asa" {
  type     = string
  default  = null
  nullable = true
}
variable "local_gateway_address_space_asa" {
  type     = list(string)
  default  = null
  nullable = true
}
variable "local_gateway_bgp_asn_asa" {
  type     = number
  default  = null
  nullable = true
}
variable "local_gateway_bgp_peer_ip_asa" {
  type     = string
  default  = null
  nullable = true
}
variable "vpn_connection_name_asa" {
  type     = string
  default  = null
  nullable = true
}
variable "vpn_shared_key_asa" {
  type     = string
  default  = null
  nullable = true
}
# Private DNS
variable "zone_name" { type = string }
variable "records" {
  type = map(object({
    ips = list(string)
    ttl = optional(number, 300)
  }))
}


variable "tags" {
  type    = map(string)
  default = {}
}


# The Azure AD objectId of your Azure DevOps service connection principal.
variable "ado_sp_object_id" { type = string }

# KV security setting
variable "enable_kv_rbac" {
  description = "Enable RBAC-based data-plane authorization on Key Vault."
  type        = bool
  default     = true
}
variable "purge_protection_enabled" {
  description = "Protect against force-deletion of the Key Vault."
  type        = bool
  default     = true
}
variable "soft_delete_retention_days" {
  description = "Retention for soft-deleted Key Vault items."
  type        = number
  default     = 90
}
variable "kv_public_network_access_enabled" {
  description = "Allow public network access. Consider setting to false with private endpoints."
  type        = bool
  default     = true
}

# ACR
variable "acr_name" {
  type    = string
  default = null
}
variable "acr_public_network_access_enabled" {
  type        = bool
  description = "Enable the ACR public endpoint"
  default     = true
}
variable "acr_allowed_ip_cidrs" {
  type        = list(string)
  description = "Public IP/CIDR allowlist for ACR firewall"
  default     = []
}


# Web App & Plan
variable "enable_app_service_plan" {
  type        = bool
  description = "Enable App Service Plan deployment."
  default     = false
}
variable "web_app_name" {
  type    = string
  default = null
}
variable "app_service_plans" {
  description = "Map of App Service Plans to create"
  type = map(object({
    sku               = string
    log_workspace_key = string
    project_id        = optional(string)
    costcenter        = optional(string)
  }))
  default = {}
}
variable "app_service_plan_sku" {
  type    = string
  default = "P1v3"
}
variable "app_service_plan_tier" {
  type    = string
  default = "PremiumV3"
}

# Log Analytics Workspaces
variable "log_analytics_workspaces" {
  description = "Map of Log Analytics Workspaces to create per project"
  type = map(object({
    sku               = string
    retention_in_days = number
    project_id        = optional(string)
    costcenter        = optional(string)
  }))
  default = {}
}
variable "infra_log_analytics_key" {
  description = "The key of the Log Analytics Workspace used for shared infrastructure (ACR, Key Vault)."
  type        = string
}

# SnowFlake Private Endpoint
variable "enable_snowflake_pep" {
  type        = bool
  description = "Enable Snowflake Private Endpoint deployment."
  default     = false
}
variable "snowflake_pep_name" {
  type    = string
  default = null
}
variable "snowflake_pls_alias" {
  type        = string
  description = "The privatelink-pls-id value from Snowflake"
  default     = null
}
variable "snowflake_pep_subnet_name" {
  type        = string
  description = "The name of the subnet to deploy the Snowflake Private Endpoint into"
  default     = null
}

# Application Gateway L4 Proxy
variable "appgw_backend_fqdns" {
  type        = list(string)
  description = "List of backend FQDNs the AppGW distributes TCP traffic across."
}
variable "appgw_project_id" {
  type        = string
  description = "project_id tag value for the Application Gateway."
  default     = null
  nullable    = true
}
variable "appgw_costcenter" {
  type        = string
  description = "costcenter tag value for the Application Gateway."
  default     = null
  nullable    = true
}
variable "appgw_ports" {
  type        = list(number)
  description = "TCP ports exposed by the AppGW and forwarded 1:1 to the backend."
  default     = [8443]
}
variable "enable_appgw" {
  type    = bool
  default = false
}
variable "appgw_name" {
  type    = string
  default = null
}
variable "appgw_subnet_name" {
  type    = string
  default = null
}
variable "appgw_pl_subnet_name" {
  type    = string
  default = null
}
variable "appgw_private_ip" {
  type    = string
  default = null
}
