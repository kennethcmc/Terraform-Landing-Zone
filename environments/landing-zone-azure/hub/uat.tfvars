# Enable Flag
enable_windows_vm       = false
enable_vpn_gateway      = false
enable_gcp_vpn_tunnel   = false
enable_asa_vpn_tunnel   = false
enable_acr              = false
enable_app_service_plan = false

location           = "canadacentral"
rg_name            = "rg-lzazu-uat-cc"
kv_name            = "kvt-lzazu-uat-cc"
vnet_name          = "vnet-lzazu-uat-cc"
vnet_address_space = ["10.22.0.0/16"]
subnets = {
  "snet-lzazu-uat-cc-a"   = ["10.22.0.0/24"]   # VM subnet
  "GatewaySubnet"         = ["10.22.1.0/24"]   # Required for VPN Gateway
  "snet-cb-webapp-uat"    = ["10.22.11.0/24"]  # For Core Banking WebApp
  "snet-cb-aca-uat"       = ["10.22.12.0/24"]  # For Core Banking Azure Container App Backend
  "snet-carla-webapp-uat" = ["10.22.21.0/24"]  # For CarLA WebApp
  "snet-carla-aca-uat"    = ["10.22.22.0/24"]  # For CarLa Azure Container App Backend
  "snet-privatelink-uat"  = ["10.22.250.0/24"] # For Private Link or Private Endpoint
}
webapp_subnet_names = ["snet-cb-webapp-uat", "snet-carla-webapp-uat"]
aca_subnet_names    = ["snet-cb-aca-uat", "snet-carla-aca-uat"]
vm_subnet_name      = "snet-lzazu-uat-cc-a"
# Route Table Security Rules
restricted_environment_cidrs = ["10.21.0.0/16", "10.25.0.0/16"] # Blocks DEV and Prod universally
projects_blocking_gcp        = ["snet-carla-aca-uat"]           # Tells Terraform to apply the GCP Blackhole to CarLA
allowed_gbc_source_cidrs = [
  "184.70.68.58",
  "173.183.145.107",
  "208.118.104.196/30",
  "208.118.104.200/30",
  "208.118.104.204/31",
  "208.118.104.206/32"
]
gcp_address_space = "10.20.0.0/24"
vm_name           = "vm-lzazu-uat-cc"
os_disk_size_gb   = 128
# VPN Gateway
vpn_gateway_name    = "vng-azure-gcp-uat"
vpn_gateway_bgp_asn = 65515
apipa_addresses     = ["169.254.22.2", "169.254.22.6"]
# GCP Tunnels 1
local_network_gateway_name_gcp_1 = "lng-gcp-uat-1"
local_gateway_address_gcp_1      = "34.152.69.87"
local_gateway_bgp_peer_ip_gcp_1  = "169.254.22.1"
vpn_connection_name_gcp_1        = "conn-azure-gcp-uat-1"
# GCP Tunnels 2
local_network_gateway_name_gcp_2 = "lng-gcp-uat-2"
local_gateway_address_gcp_2      = "34.104.115.108"
local_gateway_bgp_peer_ip_gcp_2  = "169.254.22.5"
vpn_connection_name_gcp_2        = "conn-azure-gcp-uat-2"
# Common for both GCP tunnels
local_gateway_address_space_gcp = ["10.20.0.0/24"] # GCP subnet
local_gateway_bgp_asn_gcp       = 65501
# ASA Tunnel
local_network_gateway_name_asa  = "lng-asa-uat"
local_gateway_address_asa       = "208.118.104.196"
local_gateway_address_space_asa = ["172.16.10.0/24", "10.1.0.0/23"] # ASA internal networks
local_gateway_bgp_asn_asa       = null
local_gateway_bgp_peer_ip_asa   = null
vpn_connection_name_asa         = "conn-azure-asa-uat"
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

# App Service Plan
app_service_plans = {
  "gbc-cb-asp-uat" = {
    sku               = "B1"
    log_workspace_key = "log-cb-uat-cc"
  }
  "gbc-carla-asp-uat" = {
    sku               = "B1"
    log_workspace_key = "log-carla-uat-cc"
  }
}

# Log Analytics Workspaces
log_analytics_workspaces = {
  "log-cb-uat-cc" = {
    sku               = "PerGB2018"
    retention_in_days = 30
  }
  "log-carla-uat-cc" = {
    sku               = "PerGB2018"
    retention_in_days = 30
  }
  "log-infra-uat-cc" = {
    sku               = "PerGB2018"
    retention_in_days = 30
  }
}
infra_log_analytics_key = "log-infra-uat-cc"


tags = {
  environment = "uat"
  ManagedBy   = "Terraform-Landing-Zone"
  owner       = "DTI"
}
