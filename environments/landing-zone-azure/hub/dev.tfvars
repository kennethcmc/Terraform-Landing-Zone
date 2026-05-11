# Enable Flag
enable_windows_vm       = false
enable_vpn_gateway      = true
enable_gcp_vpn_tunnel   = true
enable_asa_vpn_tunnel   = true
enable_acr              = true
enable_app_service_plan = false
enable_snowflake_pep    = true
enable_dns_resolver     = true
enable_appgw            = true

location     = "canadacentral"
rg_name      = "rg-lzazu-dev-cc"
saga_rg_name = "rg-esb-saga-dev"
# Saga WebApp SP (ADO service connection for Core Banking project)
saga_webapp_sp_object_id = "20a5f43a-4557-4253-a9c0-b0b85fdc622a"
saga_rbac_admin_allowed_role_ids = [
  "0ad04412-c4d5-4796-b79c-f76d14c8d402",
  "4f6d3b9b-027b-4f4c-9142-0e5a2a2247e0",
  "b7e6dc6d-f1e8-4753-8033-0f276bb0955b",
  "974c5e8b-45b9-4653-ba55-5f855dd0fb88",
  "0a9a7e1f-b9d0-4cc4-a60d-0319b160aaa3",
  "69a216fc-b8fb-44d8-bc22-1f3c2cd27a39",
]
kv_name            = "kvt-lzazu-dev-cc"
vnet_name          = "vnet-lzazu-dev-cc"
vnet_address_space = ["10.21.0.0/16"]
subnets = {
  "snet-lzazu-dev-cc-a"   = ["10.21.0.0/24"]   # VM subnet
  "GatewaySubnet"         = ["10.21.1.0/24"]   # Required for VPN Gateway
  "snet-cb-webapp-dev"    = ["10.21.11.0/24"]  # For Core Banking WebApp
  "snet-cb-aca-dev"       = ["10.21.12.0/24"]  # For Core Banking Azure Container App Backend
  "snet-cb-aci-dev"       = ["10.21.13.0/24"]  # For Core Banking Azure Container Instance
  "snet-carla-webapp-dev" = ["10.21.21.0/24"]  # For CarLA WebApp
  "snet-carla-aca-dev"    = ["10.21.22.0/24"]  # For CarLa Azure Container App Backend
  "snet-dns-inbound-dev"  = ["10.21.249.0/24"] # For Azure DNS Resolver 
  "snet-privatelink-dev"  = ["10.21.250.0/24"] # For Private Link or Private Endpoint
  "snet-appgw-dev"        = ["10.21.251.0/24"] # For Application Gateway
}
webapp_subnet_names = ["snet-cb-webapp-dev", "snet-carla-webapp-dev"]
aca_subnet_names    = ["snet-cb-aca-dev", "snet-carla-aca-dev"]
aci_subnet_map = {
  "snet-cb-aci-dev" = "snet-cb-aca-dev"
}
vm_subnet_name           = "snet-lzazu-dev-cc-a"
dns_inbound_subnet_names = ["snet-dns-inbound-dev"]
# Route Table Security Rules
restricted_environment_cidrs = ["10.22.0.0/16", "10.25.0.0/16"] # Blocks UAT and Prod universally
projects_blocking_gcp        = ["snet-carla-aca-dev"]           # Tells Terraform to apply the GCP Blackhole to CarLA
allowed_gbc_source_cidrs = [
  "184.70.68.58",
  "173.183.145.107",
  "208.118.104.196/30",
  "208.118.104.200/30",
  "208.118.104.204/31",
  "208.118.104.206/32"
]
gcp_address_space = "10.20.0.0/24"
vm_name           = "vm-lzazu-dev-cc"
os_disk_size_gb   = 128
# VPN Gateway
vpn_gateway_name    = "vng-azure-gcp-dev"
vpn_gateway_bgp_asn = 65515
apipa_addresses     = ["169.254.21.2", "169.254.21.6"]
# GCP Tunnels 1
local_network_gateway_name_gcp_1 = "lng-gcp-dev-1"
local_gateway_address_gcp_1      = "34.152.69.83"
local_gateway_bgp_peer_ip_gcp_1  = "169.254.21.1"
vpn_connection_name_gcp_1        = "conn-azure-gcp-dev-1"
# GCP Tunnels 2
local_network_gateway_name_gcp_2 = "lng-gcp-dev-2"
local_gateway_address_gcp_2      = "34.177.65.241"
local_gateway_bgp_peer_ip_gcp_2  = "169.254.21.5"
vpn_connection_name_gcp_2        = "conn-azure-gcp-dev-2"
# Common for both GCP tunnels
local_gateway_address_space_gcp = ["10.20.0.0/24"] # GCP subnet
local_gateway_bgp_asn_gcp       = 65501
# ASA Tunnel
local_network_gateway_name_asa  = "lng-asa-dev"
local_gateway_address_asa       = "208.118.104.196"
local_gateway_address_space_asa = ["172.16.10.0/24", "10.1.0.0/23"] # ASA internal networks
local_gateway_bgp_asn_asa       = null
local_gateway_bgp_peer_ip_asa   = null
vpn_connection_name_asa         = "conn-azure-asa-dev"
# Private DNS
zone_name = "tmachine.io"
records = {
  "ops.maudie.staging.saas" = {
    ips = ["10.20.0.60"]
    ttl = 300
  }
  "coreapps.maudie.staging.saas" = {
    ips = ["10.20.0.60"]
    ttl = 300
  }
  "core-api.maudie.staging.saas" = {
    ips = ["10.20.0.60"]
    ttl = 300
  }
  "edge-functions-api.maudie.staging.saas" = {
    ips = ["10.20.0.60"]
    ttl = 300
  }
  "data-loader-api.maudie.staging.saas" = {
    ips = ["10.20.0.60"]
    ttl = 300
  }
  "workflows-api.maudie.staging.saas" = {
    ips = ["10.20.0.60"]
    ttl = 300
  }
  "bootstrap.kafka.maudie.staging.saas" = {
    ips = ["10.20.0.61"]
    ttl = 300
  }
  "broker-0.kafka.maudie.staging.saas" = {
    ips = ["10.20.0.61"]
    ttl = 300
  }
  "broker-1.kafka.maudie.staging.saas" = {
    ips = ["10.20.0.61"]
    ttl = 300
  }
  "broker-2.kafka.maudie.staging.saas" = {
    ips = ["10.20.0.61"]
    ttl = 300
  }
  "bootstrap.oauth.kafka.maudie.staging.saas" = {
    ips = ["10.20.0.61"]
    ttl = 300
  }
  "broker-0.oauth.kafka.maudie.staging.saas" = {
    ips = ["10.20.0.61"]
    ttl = 300
  }
  "broker-1.oauth.kafka.maudie.staging.saas" = {
    ips = ["10.20.0.61"]
    ttl = 300
  }
  "broker-2.oauth.kafka.maudie.staging.saas" = {
    ips = ["10.20.0.61"]
    ttl = 300
  }
}
# ACR
acr_name                          = "gbclzoneacr"
acr_public_network_access_enabled = true
acr_allowed_ip_cidrs = [
  "184.70.68.58/32",
  "173.183.145.107/32",
  "208.118.104.196/30",
  "208.118.104.200/30",
  "208.118.104.204/31",
  "208.118.104.206/32"
]

# App Service Plan
app_service_plans = {
  "gbc-cb-asp-dev" = {
    sku               = "B1"
    log_workspace_key = "log-cb-dev-cc"
    project_id        = "Project-CoreBanking"
    costcenter        = "Billing-CoreBanking"
  }
}

# Log Analytics Workspaces
log_analytics_workspaces = {
  "log-cb-dev-cc" = {
    sku               = "PerGB2018"
    retention_in_days = 30
    project_id        = "Project-CoreBanking"
    costcenter        = "Billing-CoreBanking"
  }
  "log-infra-dev-cc" = {
    sku               = "PerGB2018"
    retention_in_days = 30
  }
}
infra_log_analytics_key = "log-infra-dev-cc"

# Snowflake Configuration
snowflake_pep_name        = "pep-snowflake-dev"
snowflake_pep_subnet_name = "snet-privatelink-dev"
snowflake_pls_alias       = "sf-pvlinksvc-azcanadacentral.70fb0911-94f9-497d-99f8-98eeaea59542.canadacentral.azure.privatelinkservice"

# Application Gateway L4 Proxy
appgw_name           = "appgw-snowflake-tcp-dev"
appgw_subnet_name    = "snet-appgw-dev"
appgw_pl_subnet_name = "snet-privatelink-dev"
appgw_private_ip     = "10.21.251.10"

# --- Backend Resolution Strategy ---
appgw_backend_fqdns = [
  "node1.tm-kafka-proxy-dev.generalbank.ca",
  "node2.tm-kafka-proxy-dev.generalbank.ca",
]
appgw_ports      = [8443, 8082, 8083]
appgw_project_id = "Project-CoreBanking"
appgw_costcenter = "Billing-CoreBanking"

tags = {
  environment = "dev"
  ManagedBy   = "Terraform-Landing-Zone"
  owner       = "DTI"
}
