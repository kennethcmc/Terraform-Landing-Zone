# ──────────────────────────────────────────────────────────────────────────────
# Virtual Network & Subnets
# ──────────────────────────────────────────────────────────────────────────────
resource "azurerm_virtual_network" "this" {
  name                = var.vnet_name
  location            = var.location
  resource_group_name = var.resource_group_name
  address_space       = var.vnet_address_space
  tags                = var.tags
}

resource "azurerm_subnet" "subnets" {
  for_each             = var.subnets
  name                 = each.key
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = each.value
  private_link_service_network_policies_enabled = each.key == var.appgw_pl_subnet_name ? false : true

  # Dynamic WebApp Delegation
  dynamic "delegation" {
    for_each = contains(var.webapp_subnet_names, each.key) ? [1] : []
    content {
      name = "webapp-delegation"
      service_delegation {
        name    = "Microsoft.Web/serverFarms"
        actions = ["Microsoft.Network/virtualNetworks/subnets/action"]
      }
    }
  }
  
  # Dynamic Azure Container App Delegation
  dynamic "delegation" {
    for_each = contains(var.aca_subnet_names, each.key) ? [1] : []
    content {
      name = "aca-delegation"
      service_delegation {
        name    = "Microsoft.App/environments"
        actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
      }
    }
  }

  # Dynamic Azure Container Instance Delegation
  dynamic "delegation" {
    for_each = contains(keys(var.aci_subnet_map), each.key) ? [1] : []
    content {
      name = "aci-delegation"
      service_delegation {
        name    = "Microsoft.ContainerInstance/containerGroups"
        actions = ["Microsoft.Network/virtualNetworks/subnets/action"]
      }
    }
  }

  # Dynamic Azure DNS Private Resolver Delegation
  dynamic "delegation" {
    for_each = contains(var.dns_inbound_subnet_names, each.key) ? [1] : []
    content {
      name = "dns-inbound-delegation"
      service_delegation {
        name    = "Microsoft.Network/dnsResolvers"
        actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
      }
    }
  }
}

# ──────────────────────────────────────────────────────────────────────────────
# 1. Base NSG (For WebApps & PrivateLink - NO SSH/RDP)
# ──────────────────────────────────────────────────────────────────────────────
resource "azurerm_network_security_group" "base_nsg" {
  name                = "${var.vnet_name}-base-nsg"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags
}

# Allow Inbound Traffic from Company Network (VPN)
resource "azurerm_network_security_rule" "allow_company_inbound" {
  name                        = "allow-company-network"
  priority                    = 150 
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "*"
  source_port_range           = "*"
  destination_port_range      = "*" 
  source_address_prefixes     = var.company_network_cidrs
  destination_address_prefix  = "*"
  resource_group_name         = var.resource_group_name
  network_security_group_name = azurerm_network_security_group.base_nsg.name
}

# Allow GCP Traffic
resource "azurerm_network_security_rule" "allow_gcp_all" {
  name                        = "alltraffic-from-gcp"
  priority                    = 300
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "*"
  source_port_range           = "*"
  destination_port_range      = "*"
  source_address_prefix       = var.gcp_address_space
  destination_address_prefix  = "*"
  resource_group_name         = var.resource_group_name
  network_security_group_name = azurerm_network_security_group.base_nsg.name
}
# Allow Outbound GCP Traffic (PrivateLink/ILB routing across VPN)
resource "azurerm_network_security_rule" "allow_gcp_outbound" {
  name                        = "allow-outbound-to-gcp"
  priority                    = 300
  direction                   = "Outbound"
  access                      = "Allow"
  protocol                    = "*"
  source_port_range           = "*"
  destination_port_range      = "*"
  source_address_prefix       = "*"
  destination_address_prefix  = var.gcp_address_space
  resource_group_name         = var.resource_group_name
  network_security_group_name = azurerm_network_security_group.base_nsg.name
}

# ──────────────────────────────────────────────────────────────────────────────
# 2. VM / Jumpbox NSG (Allows SSH & RDP via Public IP)
# ──────────────────────────────────────────────────────────────────────────────
resource "azurerm_network_security_group" "vm_nsg" {
  count               = var.vm_subnet_name != "" ? 1 : 0
  name                = "${var.vm_subnet_name}-nsg"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags
}

locals {
  ip_rules = { for idx, ip in var.allowed_gbc_source_cidrs : idx => ip }
}

resource "azurerm_network_security_rule" "ssh_allow" {
  for_each                    = local.ip_rules
  name                        = "ssh-allow-${replace(each.value, "/", "_")}"
  priority                    = 100 + each.key
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "Tcp"
  source_port_range           = "*"
  destination_port_range      = "22"
  source_address_prefix       = each.value
  destination_address_prefix  = "*"
  resource_group_name         = var.resource_group_name
  network_security_group_name = azurerm_network_security_group.vm_nsg[0].name
}

resource "azurerm_network_security_rule" "rdp_allow" {
  for_each                    = local.ip_rules
  name                        = "rdp-allow-${replace(each.value, "/", "_")}"
  priority                    = 200 + each.key
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "Tcp"
  source_port_range           = "*"
  destination_port_range      = "3389"
  source_address_prefix       = each.value
  destination_address_prefix  = "*"
  resource_group_name         = var.resource_group_name
  network_security_group_name = azurerm_network_security_group.vm_nsg[0].name
}

# Allow Inbound Traffic from Company Network (VPN) to the VM
resource "azurerm_network_security_rule" "vm_allow_company_inbound" {
  count                       = var.vm_subnet_name != "" ? 1 : 0
  name                        = "allow-company-network"
  priority                    = 150 # Sits neatly between SSH (100+) and RDP (200+)
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "*"
  source_port_range           = "*"
  destination_port_range      = "*"
  source_address_prefixes     = var.company_network_cidrs
  destination_address_prefix  = "*"
  resource_group_name         = var.resource_group_name
  network_security_group_name = azurerm_network_security_group.vm_nsg[0].name
}

# Allow GCP Traffic to the VM
resource "azurerm_network_security_rule" "vm_allow_gcp_all" {
  count                       = var.vm_subnet_name != "" ? 1 : 0
  name                        = "alltraffic-from-gcp"
  priority                    = 300 # Sits safely after RDP
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "*"
  source_port_range           = "*"
  destination_port_range      = "*"
  source_address_prefix       = var.gcp_address_space
  destination_address_prefix  = "*"
  resource_group_name         = var.resource_group_name
  network_security_group_name = azurerm_network_security_group.vm_nsg[0].name
}

# ──────────────────────────────────────────────────────────────────────────────
# Base & VM NSG Associations
# ──────────────────────────────────────────────────────────────────────────────
# Attach Base NSG to WebApps and PrivateLink (Everything except Gateway, ACA, and VM)
resource "azurerm_subnet_network_security_group_association" "base_assoc" {
  for_each = {
    for k, v in azurerm_subnet.subnets : k => v
    if k != "GatewaySubnet" &&
       !contains(var.aca_subnet_names, k) &&
       !contains(keys(var.aci_subnet_map), k) &&
       k != var.vm_subnet_name &&
       k != var.appgw_subnet_name
  }
  subnet_id                 = each.value.id
  network_security_group_id = azurerm_network_security_group.base_nsg.id
}

# Attach VM NSG strictly to the VM Subnet
resource "azurerm_subnet_network_security_group_association" "vm_assoc" {
  count                     = var.vm_subnet_name != "" ? 1 : 0
  subnet_id                 = azurerm_subnet.subnets[var.vm_subnet_name].id
  network_security_group_id = azurerm_network_security_group.vm_nsg[0].id
}


# ──────────────────────────────────────────────────────────────────────────────
# 3. Backend NSG (ACA Internal) - Dynamically built for each project
# ──────────────────────────────────────────────────────────────────────────────
resource "azurerm_network_security_group" "aca_nsg" {
  for_each            = toset(var.aca_subnet_names)
  name                = "${each.key}-nsg"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags
}

# Rule: Allow Specific WebApp -> Backend (and VM) on ALL ports
resource "azurerm_network_security_rule" "aca_allow_internal_clients" {
  for_each                    = toset(var.aca_subnet_names)
  name                        = "AllowOwnWebappAndVM"
  priority                    = 100
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "*"
  source_port_range           = "*"
  destination_port_range      = "*"

  # DYNAMIC LOOKUP: Finds the exact matching WebApp subnet by index, plus the VM subnet
  source_address_prefixes = compact([
    lookup(var.subnets, var.webapp_subnet_names[index(var.aca_subnet_names, each.key)], [""])[0],
    var.vm_subnet_name != "" ? lookup(var.subnets, var.vm_subnet_name, [""])[0] : ""
  ])

  destination_address_prefix  = "*"
  resource_group_name         = var.resource_group_name
  network_security_group_name = azurerm_network_security_group.aca_nsg[each.key].name
}

# Rule: Deny All Other Projects' Subnets explicitly on ALL ports
resource "azurerm_network_security_rule" "aca_deny_other_projects" {
  for_each                    = toset(var.aca_subnet_names)
  name                        = "DenyOtherProjects"
  priority                    = 110
  direction                   = "Inbound"
  access                      = "Deny"
  protocol                    = "*"
  source_port_range           = "*"
  destination_port_range      = "*"

  # DYNAMIC LOOKUP: Iterates through all WebApp and ACA subnets, 
  # but explicitly EXCLUDES the subnets belonging to the current project.
  source_address_prefixes = compact(concat(
    [for i, w in var.webapp_subnet_names : lookup(var.subnets, w, [""])[0] if i != index(var.aca_subnet_names, each.key)],
    [for i, a in var.aca_subnet_names : lookup(var.subnets, a, [""])[0] if i != index(var.aca_subnet_names, each.key)]
  ))
  
  destination_address_prefix  = "*"
  resource_group_name         = var.resource_group_name
  network_security_group_name = azurerm_network_security_group.aca_nsg[each.key].name
}

# Association: Attach each project's ACA NSG to its specific ACA Subnet
resource "azurerm_subnet_network_security_group_association" "aca_assoc" {
  for_each                  = toset(var.aca_subnet_names)
  subnet_id                 = azurerm_subnet.subnets[each.key].id
  network_security_group_id = azurerm_network_security_group.aca_nsg[each.key].id
}

# Association: Attach the parent project's ACA NSG to each ACI Subnet
resource "azurerm_subnet_network_security_group_association" "aci_assoc" {
  for_each                  = var.aci_subnet_map
  subnet_id                 = azurerm_subnet.subnets[each.key].id
  network_security_group_id = azurerm_network_security_group.aca_nsg[each.value].id
}


# ──────────────────────────────────────────────────────────────────────────────
# 4. Dynamic Route Tables (One per project for Layer 3 Zero Trust)
# ──────────────────────────────────────────────────────────────────────────────
resource "azurerm_route_table" "project_rt" {
  for_each                      = toset(var.aca_subnet_names)
  name                          = "${replace(each.key, "-aca", "")}-rt" 
  location                      = var.location
  resource_group_name           = var.resource_group_name
  bgp_route_propagation_enabled = true
  tags                          = var.tags

  # 1. Dynamically block UAT & Prod
  dynamic "route" {
    for_each = var.restricted_environment_cidrs
    content {
      name           = "blackhole-env-${replace(route.value, "/", "-")}"
      address_prefix = route.value
      next_hop_type  = "None"
    }
  }

  # 2. Dynamically block OTHER projects' WebApp subnets
  dynamic "route" {
    for_each = [for i, w in var.webapp_subnet_names : w if i != index(var.aca_subnet_names, each.key)]
    content {
      name           = "blackhole-other-webapp-${route.value}"
      address_prefix = var.subnets[route.value][0]
      next_hop_type  = "None"
    }
  }

  # 3. Dynamically block OTHER projects' ACA subnets
  dynamic "route" {
    for_each = [for i, a in var.aca_subnet_names : a if i != index(var.aca_subnet_names, each.key)]
    content {
      name           = "blackhole-other-aca-${route.value}"
      address_prefix = var.subnets[route.value][0]
      next_hop_type  = "None"
    }
  }

  # 4. Conditionally block GCP (Only if this project is in the restricted list)
  dynamic "route" {
    for_each = contains(var.projects_blocking_gcp, each.key) ? [var.gcp_address_space] : []
    content {
      name           = "blackhole-gcp"
      address_prefix = route.value
      next_hop_type  = "None"
    }
  }
}

# Attach Route Table to the WebApp Subnets
resource "azurerm_subnet_route_table_association" "webapp_rt_assoc" {
  for_each       = toset(var.aca_subnet_names)
  subnet_id      = azurerm_subnet.subnets[var.webapp_subnet_names[index(var.aca_subnet_names, each.key)]].id
  route_table_id = azurerm_route_table.project_rt[each.key].id
}

# Attach Route Table to the ACA Subnets
resource "azurerm_subnet_route_table_association" "aca_rt_assoc" {
  for_each       = toset(var.aca_subnet_names)
  subnet_id      = azurerm_subnet.subnets[each.key].id
  route_table_id = azurerm_route_table.project_rt[each.key].id
}

# Attach parent project's Route Table to the ACI Subnets
resource "azurerm_subnet_route_table_association" "aci_rt_assoc" {
  for_each       = var.aci_subnet_map
  subnet_id      = azurerm_subnet.subnets[each.key].id
  route_table_id = azurerm_route_table.project_rt[each.value].id
}
