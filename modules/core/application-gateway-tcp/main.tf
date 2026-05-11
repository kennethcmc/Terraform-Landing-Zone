terraform {
  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.0"
    }
  }
}

resource "azurerm_public_ip" "this" {
  name                = "${var.name}-pip"
  resource_group_name = var.resource_group_name
  location            = var.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = var.tags
}

data "azurerm_resource_group" "this" {
  name = var.resource_group_name
}

# Create the exact Resource ID string required by Azure's API
locals {
  appgw_id = "${data.azurerm_resource_group.this.id}/providers/Microsoft.Network/applicationGateways/${var.name}"
}

# The AzAPI Escape Hatch (Bypasses azurerm limitations)
resource "azapi_resource" "appgw" {
  type      = "Microsoft.Network/applicationGateways@2023-11-01"
  name      = var.name
  parent_id = data.azurerm_resource_group.this.id
  location  = var.location
  tags      = var.tags

  body = {
    properties = {
      sku = {
        name     = "Standard_v2"
        tier     = "Standard_v2"
        capacity = 1
      }
      gatewayIPConfigurations = [
        {
          name       = "appgw-ip-config"
          properties = { subnet = { id = var.appgw_subnet_id } }
        }
      ]
      privateLinkConfigurations = [
        {
          name = "appGwPrivateLinkConfig"
          properties = {
            ipConfigurations = [
              {
                name = "pl-ip-config"
                properties = {
                  privateIPAllocationMethod = "Dynamic"
                  subnet                    = { id = var.private_link_subnet_id }
                  primary                   = true
                }
              }
            ]
          }
        }
      ]
      frontendIPConfigurations = [
        {
          name       = "public-frontend"
          properties = { publicIPAddress = { id = azurerm_public_ip.this.id } }
        },
        {
          name = "private-frontend"
          properties = {
            privateIPAllocationMethod = "Static"
            privateIPAddress          = var.private_ip_address
            subnet                    = { id = var.appgw_subnet_id }
            privateLinkConfiguration  = { id = "${local.appgw_id}/privateLinkConfigurations/appGwPrivateLinkConfig" }
          }
        }
      ]
      # One frontend port per exposed TCP port
      frontendPorts = [
        for p in var.ports : {
          name       = "port-${p}"
          properties = { port = p }
        }
      ]
      # Backend pool — one entry per FQDN (multi-node support)
      backendAddressPools = [
        {
          name = "kafka-proxy-backend"
          properties = {
            backendAddresses = [for fqdn in var.backend_fqdns : { fqdn = fqdn }]
          }
        }
      ]
      # One backend setting per port (same-port passthrough)
      backendSettingsCollection = [
        for p in var.ports : {
          name = "tcp-settings-${p}"
          properties = {
            port     = p
            protocol = "Tcp"
            timeout  = 60
          }
        }
      ]
      # One listener per port, bound to the private frontend
      listeners = [
        for p in var.ports : {
          name = "tcp-listener-${p}"
          properties = {
            frontendIPConfiguration = { id = "${local.appgw_id}/frontendIPConfigurations/private-frontend" }
            frontendPort            = { id = "${local.appgw_id}/frontendPorts/port-${p}" }
            protocol                = "Tcp"
          }
        }
      ]
      # One routing rule per listener; priorities must be unique
      routingRules = [
        for idx, p in var.ports : {
          name = "tcp-route-${p}"
          properties = {
            ruleType           = "Basic"
            priority           = 100 + idx
            listener           = { id = "${local.appgw_id}/listeners/tcp-listener-${p}" }
            backendAddressPool = { id = "${local.appgw_id}/backendAddressPools/kafka-proxy-backend" }
            backendSettings    = { id = "${local.appgw_id}/backendSettingsCollection/tcp-settings-${p}" }
          }
        }
      ]
    }
  }
}
