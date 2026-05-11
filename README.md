# Terraform Landing Zone — Azure (GBC)

Terraform IaC for General Bank of Canada's Azure landing zone. The repo provisions the **hub** of a hub-and-spoke topology (dev / uat / prod), plus a **shared monitoring** stack at the subscription scope.

> Regulated environment. Every change goes through a pipeline with plan + manual Apply approval; nothing is `terraform apply`-d from a workstation.

---

## Table of Contents

1. [Repository Layout](#repository-layout)
2. [Stacks (Environments)](#stacks-environments)
3. [Module Catalog](#module-catalog)
4. [Network Design](#network-design)
5. [Cross-Cloud Connectivity](#cross-cloud-connectivity)
6. [Provider & Tooling Versions](#provider--tooling-versions)
7. [State Backend](#state-backend)
8. [Bootstrap / One-Time Setup](#bootstrap--one-time-setup)
9. [CI/CD Pipelines](#cicd-pipelines)
10. [Pipeline Variable Groups](#pipeline-variable-groups)
11. [Local Development Workflow](#local-development-workflow)
12. [Adding a New Environment](#adding-a-new-environment)
13. [Naming Conventions](#naming-conventions)
14. [Compliance Notes](#compliance-notes)

---

## Repository Layout

```
.
├── .azuredevops/                          # Azure Pipelines YAML (CI/CD definitions)
│   ├── azure-pipelines-lzazu-multi-env.yml         # Hub: dev / uat / prod
│   └── azure-pipelines-shared-monitoring.yml       # Subscription-wide monitoring
│
├── environments/                          # Terraform "root modules" — what gets applied
│   ├── landing-zone-azure/
│   │   └── hub/                           # Hub stack: VNet, VPN, KV, ACR, AppGW, etc.
│   │       ├── backend-dev.conf           # Remote state config — dev
│   │       ├── backend-uat.conf           # Remote state config — uat
│   │       ├── dev.tfvars                 # Variable values — dev
│   │       ├── uat.tfvars                 # Variable values — uat
│   │       ├── main.tf                    # Composition root
│   │       ├── providers.tf               # azurerm provider + remote backend
│   │       ├── variables.tf               # All inputs
│   │       └── versions.tf                # Required versions
│   │
│   └── shared-monitoring/                 # Subscription-scoped monitoring stack
│       ├── backend-shared.conf
│       ├── global.tfvars
│       ├── main.tf
│       ├── providers.tf
│       ├── variables.tf
│       └── versions.tf
│
└── modules/                               # Reusable Terraform modules
    ├── core/
    │   ├── application-gateway-tcp/       # L4 (TCP) AppGW — Snowflake proxy
    │   ├── compute/
    │   │   └── windows-vm/                # Windows test/jumpbox VM
    │   ├── container-registry/            # ACR (Premium, IP allowlist)
    │   ├── dns-resolver/                  # Azure DNS Private Resolver
    │   ├── key-vault/                     # Key Vault (RBAC, soft-delete)
    │   ├── local-network-gateway/         # On-prem / GCP / ASA gateway peer
    │   ├── log-analytics/                 # Log Analytics workspace
    │   ├── network/                       # VNet + subnets + NSGs + route tables
    │   ├── network-security-group/        # Standalone VM-NIC NSG (RDP allowlist)
    │   ├── private-dns/                   # Private DNS zone + VNet link + A records
    │   ├── private-endpoint/              # PE to a Private Link Service alias
    │   ├── resource-group/                # azurerm_resource_group
    │   ├── vpn-connection/                # IPsec connection (VPN GW ↔ LNG)
    │   └── vpn-gateway/                   # Virtual Network Gateway (BGP-enabled)
    │
    ├── identity/
    │   └── role-assignment/               # RBAC with ABAC condition support
    │
    └── monitoring/
        ├── action-group/                  # Email action group
        └── activity-log-alerts/           # Activity Log Alerts (Service Health)
```

---

## Stacks (Environments)

### 1. `environments/landing-zone-azure/hub` — Per-environment hub

The main landing zone. Each environment (`dev`, `uat`, `prod`) deploys this stack with its own `*.tfvars` and its own remote state key.

**What it provisions** (composition is in [main.tf](environments/landing-zone-azure/hub/main.tf)):

| Resource | Module | Toggle | Notes |
|---|---|---|---|
| Resource Group | `core/resource-group` | always | Hub RG (`var.rg_name`) |
| Saga Resource Group | `core/resource-group` | `var.saga_rg_name != null` | Optional second RG for the CoreBanking project |
| Saga RBAC Admin role assignment | `identity/role-assignment` | gated by `saga_webapp_sp_object_id` + allowlist | Constrained role assignment via **ABAC condition** — the SP can only assign roles whose GUID is in `saga_rbac_admin_allowed_role_ids` |
| Key Vault | `core/key-vault` | always | RBAC mode by default, purge-protection on |
| Network (VNet + subnets + NSGs + RTs) | `core/network` | always | See [Network Design](#network-design) |
| Windows test VM | `core/compute/windows-vm` | `enable_windows_vm` | Optional jumpbox |
| VM NSG | `core/network-security-group` | `enable_windows_vm && enable_vm_nsg` | RDP allowlist on the NIC |
| VPN Gateway | `core/vpn-gateway` | `enable_vpn_gateway` | BGP-enabled, GatewaySubnet required |
| Local Network Gateway × N | `core/local-network-gateway` | per-tunnel toggles | One per remote site (GCP-1, GCP-2, ASA) |
| VPN Connection × N | `core/vpn-connection` (GCP) / inline `azurerm_virtual_network_gateway_connection` (ASA) | per-tunnel toggles | GCP = BGP; ASA = policy-based selectors |
| Private DNS zone (`tmachine.io`) | `core/private-dns` | always | Linked to the VNet, A records from `var.records` |
| ACR | `core/container-registry` | `enable_acr` | Premium, IP allowlist via `acr_allowed_ip_cidrs` |
| App Service Plans | inline `azurerm_service_plan` | `enable_app_service_plan` | Map of plans, each tagged with `project_id` / `costcenter` |
| Log Analytics workspaces | `core/log-analytics` | always (map) | One per project + one shared infra workspace (`infra_log_analytics_key`) |
| Diagnostic Settings (ACR / ASP / KV / AppGW) | inline | gated by their parent | Sent to the workspace selected in the parent's config |
| Snowflake Private Endpoint | `core/private-endpoint` | `enable_snowflake_pep` | Connects to Snowflake's `privatelinkservice` alias |
| Snowflake Private DNS zones | `core/private-dns` | `enable_snowflake_pep` | `privatelink.snowflakecomputing.com` + `privatelink.snowflake.app` |
| Azure DNS Private Resolver | `core/dns-resolver` | `enable_dns_resolver && length(dns_inbound_subnet_names) > 0` | Inbound endpoint into a delegated subnet |
| Application Gateway (L4 TCP) | `core/application-gateway-tcp` | `enable_appgw` | Snowflake proxy — listens on `appgw_ports`, forwards to backend IP |
| Storage Private DNS zones | `core/private-dns` | always | `privatelink.{blob,queue,table}.core.windows.net` (records added by app pipelines via state injection) |

**AppGW backend resolution.** The AppGW backend pool uses the FQDN `var.appgw_backend_fqdn` (e.g., `tm-kafka-proxy-dev.generalbank.ca`). The A record for that name is managed by the CoreBanking-WebApp pipeline using a self-registering container pattern — the ACI updates the Private DNS Zone record on every boot, so the AppGW always resolves to the current IP without any hub pipeline involvement.

### 2. `environments/shared-monitoring` — Subscription-wide monitoring

A separate stack ([main.tf](environments/shared-monitoring/main.tf)) that provisions **7 alert rules** (1 Service Health + 6 compute Administrative) scoped to the entire subscription. Deployed **once per subscription** — not per environment. See [README-shared-monitoring.md](README-shared-monitoring.md) for the full alert catalog.

| Resource | What it creates |
|---|---|
| Resource Group | `rg-global-monitoring-cc` |
| Action Group | `ag-landingzone-global` — email to `kchan@generalbank.ca` (use common alert schema) |
| Service Health alert | `ala-servicehealth-all` — fires on any Service Health incident in the subscription |
| Compute activity alerts × 6 | One `Administrative` category alert per resource type — fires on restarts, deploys, and updates for: Web Apps, Container Instances, Container Apps, Virtual Machines, Durable Task schedulers, Application Gateways |

State is stored under the `shared-monitoring.tfstate` key.

---

## Module Catalog

All modules live under [modules/](modules/). Each module has the same shape: `main.tf`, `variables.tf`, `outputs.tf`.

### `modules/core`

| Module | Required inputs (sample) | Notes |
|---|---|---|
| **`resource-group`** | `name`, `location` | Thin wrapper for `azurerm_resource_group` |
| **`key-vault`** | `name`, `location`, `resource_group_name`, `tenant_id` | RBAC default, soft-delete 90d, purge protection on. Optional `network_acls` for IP/subnet allowlist. |
| **`network`** | `vnet_name`, `vnet_address_space`, `subnets`, `location`, `resource_group_name` | Most opinionated module. Creates VNet, subnets with delegations (WebApp / ACA / ACI / DNS Resolver), and **three NSG tiers**: `base_nsg` (WebApp/PrivateLink — no SSH/RDP), `vm_nsg` (jumpbox SSH/RDP allowlisted), `aca_nsg` per ACA project. Also generates Route Tables for environment isolation (`restricted_environment_cidrs`) and per-project GCP blackholes (`projects_blocking_gcp`). |
| **`network-security-group`** | `nsg_name`, `location`, `resource_group_name`, `nic_id`, `allowed_gbc_source_cidrs` | Standalone NSG associated to a single NIC (used for the test VM). |
| **`compute/windows-vm`** | `name`, `subnet_id`, `admin_username`, `admin_password` | Single Windows VM with optional public IP. Test/jumpbox use only — admin password is sensitive but plain. |
| **`container-registry`** | `name`, `location`, `resource_group` | Premium ACR, admin disabled by default. `allowed_ip_cidrs` populates the firewall rules. |
| **`log-analytics`** | `name`, `location`, `resource_group_name`, `tags` | Workspace, default `PerGB2018` / 30 days. |
| **`private-dns`** | `zone_name`, `records`, `resource_group_name`, `vnet_id` | Zone + VNet link + A records (`map(object({ ips, ttl }))`). Records can be empty — app repos can inject A records into the zone via remote state. |
| **`private-endpoint`** | `name`, `subnet_id`, `private_connection_resource_alias` | PE that connects to a **Private Link Service alias** (used for Snowflake; alias comes from `SYSTEM$GET_PRIVATELINK_CONFIG`). |
| **`dns-resolver`** | `name`, `virtual_network_id`, `inbound_subnet_id` | Azure DNS Private Resolver with one inbound endpoint in a delegated subnet. |
| **`vpn-gateway`** | `name`, `gateway_subnet_id`, `bgp_asn` | Default SKU `VpnGw1`, BGP enabled, supports APIPA addresses for active-active. |
| **`local-network-gateway`** | `name`, `gateway_address`, `address_space`, `bgp_asn`, `bgp_peer_ip` | Represents a remote site (GCP / Cisco ASA). |
| **`vpn-connection`** | `name`, `vpn_gateway_id`, `local_network_gateway_id`, `shared_key` | Standard IPsec connection. BGP toggle. |
| **`application-gateway-tcp`** | `name`, `appgw_subnet_id`, `private_link_subnet_id`, `backend_fqdns`, `ports`, `private_ip_address` | Layer-4 (TCP) AppGW. One listener / rule / backend setting **per port** in `ports`. Used as a Snowflake reverse proxy (8443/8082/8083). Backend pool accepts a **list** of FQDNs for multi-node support — A records maintained by the service's own pipeline (self-registering container). |

### `modules/identity`

| Module | Notes |
|---|---|
| **`role-assignment`** | Wraps `azurerm_role_assignment` with full ABAC support — `condition` + `condition_version`, `description`, principal_type. Used in `hub` to grant the Saga WebApp SP a constrained "RBAC Administrator" on the Saga RG (only allowed to assign role IDs in the allowlist). |

### `modules/monitoring`

| Module | Notes |
|---|---|
| **`action-group`** | Single email-recipient action group. Validates short-name length (≤ 12) and email syntax. Uses common alert schema. |
| **`activity-log-alerts`** | Generic Activity Log Alert. Scope is the whole subscription. Region must be `global`. `category` selects the alert type (default `ServiceHealth`; also used for `Administrative`). Optional `resource_type` filters to a specific Azure resource provider (e.g., `Microsoft.Web/sites`); leave null to match all types within the category. |

---

## Network Design

### IP plan (per environment)

Each environment is a /16. The subnet plan is consistent across environments — replace the second octet with the env's number.

| Subnet | Dev (10.21.x) | UAT (10.22.x) | Purpose |
|---|---|---|---|
| `snet-lzazu-{env}-cc-a` | `10.21.0.0/24` | `10.22.0.0/24` | VM / jumpbox |
| `GatewaySubnet` | `10.21.1.0/24` | `10.22.1.0/24` | **Required** name for VPN Gateway |
| `snet-cb-webapp-{env}` | `10.21.11.0/24` | `10.22.11.0/24` | CoreBanking WebApp (delegated to `Microsoft.Web/serverFarms`) |
| `snet-cb-aca-{env}` | `10.21.12.0/24` | `10.22.12.0/24` | CoreBanking ACA backend (delegated to `Microsoft.App/environments`) |
| `snet-cb-aci-{env}` | `10.21.13.0/24` | — | CoreBanking ACI (delegated to `Microsoft.ContainerInstance/containerGroups`; inherits ACA project's NSG/RT via `aci_subnet_map`) |
| `snet-carla-webapp-{env}` | `10.21.21.0/24` | `10.22.21.0/24` | CarLA WebApp |
| `snet-carla-aca-{env}` | `10.21.22.0/24` | `10.22.22.0/24` | CarLA ACA backend |
| `snet-dns-inbound-{env}` | `10.21.249.0/24` | — | Azure DNS Private Resolver inbound endpoint (delegated to `Microsoft.Network/dnsResolvers`) |
| `snet-privatelink-{env}` | `10.21.250.0/24` | `10.22.250.0/24` | Private Endpoints (Snowflake, etc.) |
| `snet-appgw-{env}` | `10.21.251.0/24` | — | Application Gateway L4 proxy |

> **Reserved blocks** (cross-env isolation enforced by Route Tables): dev = `10.21.0.0/16`, uat = `10.22.0.0/16`, prod = `10.25.0.0/16`. The `restricted_environment_cidrs` variable lists the CIDRs that should be **blocked** from the current environment.

### NSG tiers (created by `modules/core/network`)

1. **`base_nsg`** — applied to WebApp + Private Link subnets. Allows the corp network and GCP CIDR; **no SSH/RDP**.
2. **`vm_nsg`** (conditional on having a `vm_subnet_name`) — RDP/SSH allowed from `allowed_gbc_source_cidrs`.
3. **`aca_nsg` (one per ACA project)** — bespoke per project; ACI subnets in `aci_subnet_map` re-use the parent ACA's NSG (and Route Table).

> The standalone module `core/network-security-group` is a *different* NSG, attached at the **NIC** level for the test Windows VM. The subnet-level NSGs are the ones generated by `core/network`.

### Route Tables

`core/network` also generates Route Tables that:
- **Blackhole** the CIDRs in `restricted_environment_cidrs` (cross-env isolation).
- **Blackhole** GCP for project subnets listed in `projects_blocking_gcp` (e.g., CarLA must not see GCP).
- Forward eligible traffic to the VPN gateway / on-prem.

---

## Cross-Cloud Connectivity

Configured via the VPN modules and tfvars. Three tunnels in dev:

| Tunnel | Type | BGP | Notes |
|---|---|---|---|
| GCP-1 | Route-based IPsec | Yes (peer ASN 65501, peer IP 169.254.21.1, APIPA local 169.254.21.2) | HA pair half |
| GCP-2 | Route-based IPsec | Yes (peer IP 169.254.21.5, APIPA local 169.254.21.6) | HA pair half |
| ASA (Cisco) | **Policy-based** IPsec | **No** | Custom IPsec policy (AES256/SHA256/ECP256/PFS ECP256), traffic selectors `[10.20.0.0/24, 10.21.0.0/16]` ↔ `[172.16.10.0/24, 10.1.0.0/23]` |

Local APIPA ranges are scoped per env: `169.254.21.x` (dev), `169.254.22.x` (uat).

---

## Provider & Tooling Versions

From `versions.tf`:

| Stack | Terraform | azurerm | azapi |
|---|---|---|---|
| `landing-zone-azure/hub` | `>= 1.13.0` | `~> 4.0` | `~> 2.0` |
| `shared-monitoring` | `>= 1.6.0` | `~> 4.0` | — |

Pipeline pins **Terraform 1.14.0** (`TF_VERSION` in both pipelines).

---

## State Backend

All stacks use the **azurerm** backend in:

| Backend property | Value |
|---|---|
| Resource Group | `tfstate-rg-azu-dev` |
| Storage Account | `tfstatestgaccdev001` |
| Container | `tfstate` |

State keys:

| Stack | Key |
|---|---|
| Hub — dev | `lzazu-dev.hub.tfstate` |
| Hub — uat | `lzazu-uat.hub.tfstate` |
| Shared monitoring | `shared-monitoring.tfstate` |

---

## Bootstrap / One-Time Setup

These steps cannot be performed by the pipeline itself — they establish the foundation the pipeline runs on. Run them **once per subscription** (or once per environment, where noted), as a user/principal with elevated privilege (typically a Subscription Owner). Each is idempotent — re-running is safe.

### Why these are out of pipeline scope

The pipeline's identity (User-Assigned MI `terraform_devops_id`, Object ID `bf89c36a-a031-4bd5-9c7f-a16cb19d2d41`) deliberately does **not** hold permissions wide enough to bootstrap itself. Granting it `User Access Administrator` on `tfstate-rg-azu-dev` (so it could self-grant data-plane access on the state storage account) would expand the standing privilege of an automated identity beyond what's strictly needed for normal operation. We accept the bootstrap inconvenience as a deliberate audit trade-off.

### Prerequisites — must exist before the first pipeline run

| # | Item | Created by | Notes |
|---|---|---|---|
| 1 | **State storage account** `tfstatestgaccdev001` in RG `tfstate-rg-azu-dev` | Manual (Subscription Owner) | Container `tfstate`. Soft-delete 30 days (blob + container), versioning with 60-day version retention, HTTPS-only enabled. |
| 2 | **User-Assigned Managed Identity** `terraform_devops_id` in RG `tfstate-rg-azu-dev` | Manual | Object ID `bf89c36a-a031-4bd5-9c7f-a16cb19d2d41`, Client ID `693aef99-702a-4016-a224-964956923046` |
| 3 | **MI baseline role assignments** (see step-by-step block below) | Manual | Subscription Contributor + per-env UAA + state-account data-plane role |
| 4 | **Azure DevOps service connection** `AzureRM-landingzone-{env}-sc` | Manual (in ADO UI) | Workload Identity Federation against the MI in step 2 |
| 5 | **Azure Key Vault** `kvt-lzazu-{env}-cc` | Created by the hub stack on first apply | The KV resource is in code; secret values are not |
| 6 | **KV secret values populated** | Manual (`az keyvault secret set`) | See [Pipeline Variable Groups](#pipeline-variable-groups). Required secret names listed there. |
| 7 | **ADO Library variable groups** | Manual (in ADO UI) | `Terraform-LandingZone-{env}` (regular) and `Terraform-LandingZone-{env}-Secrets` (KV-linked). See [Pipeline Variable Groups](#pipeline-variable-groups). |
| 8 | **ADO Environments** `lz-azure-{env}` | Manual (in ADO UI) | Configure approvals/checks here — gate Apply stages |

### Step-by-step: MI role assignments (item 3)

Run as a **Subscription Owner**, once per subscription. The MI Object ID is the same across environments since the same MI backs all `AzureRM-landingzone-*-sc` service connections.

> **Windows / Git Bash (MINGW64) users:** Prefix every `az role assignment create` command with `MSYS_NO_PATHCONV=1`. Without it, Git Bash converts the leading `/subscriptions/...` scope to a Windows path and the command fails with `MissingSubscription`.

```bash
MI_OBJECT_ID=bf89c36a-a031-4bd5-9c7f-a16cb19d2d41
SUB_ID=<your subscription id>

# 1. Subscription Contributor — broad enough to create/modify most resources
MSYS_NO_PATHCONV=1 az role assignment create \
  --assignee-object-id $MI_OBJECT_ID \
  --assignee-principal-type ServicePrincipal \
  --role "Contributor" \
  --scope /subscriptions/$SUB_ID

# 2. User Access Administrator on each managed RG (needed because the hub stack
#    creates role assignments — Saga RBAC delegation, KV Secrets User, etc.)
for RG in rg-lzazu-dev-cc rg-lzazu-uat-cc rg-esb-saga-dev; do
  MSYS_NO_PATHCONV=1 az role assignment create \
    --assignee-object-id $MI_OBJECT_ID \
    --assignee-principal-type ServicePrincipal \
    --role "User Access Administrator" \
    --scope /subscriptions/$SUB_ID/resourceGroups/$RG
done

# 3. Data-plane access to the Terraform state blob
#    Required because use_azuread_auth = true is set in all backend conf files
STATE_SA_ID=$(az storage account show \
  --name tfstatestgaccdev001 \
  --resource-group tfstate-rg-azu-dev \
  --query id -o tsv)

MSYS_NO_PATHCONV=1 az role assignment create \
  --assignee-object-id $MI_OBJECT_ID \
  --assignee-principal-type ServicePrincipal \
  --role "Storage Blob Data Contributor" \
  --scope $STATE_SA_ID

# Verify everything
az role assignment list --assignee $MI_OBJECT_ID --all -o table
```

Expected output after running all three:

```
Role                            Scope
------------------------------  -----------------------------------------------------------------
Contributor                     /subscriptions/.../                              (whole sub)
User Access Administrator       /subscriptions/.../resourceGroups/rg-lzazu-dev-cc
User Access Administrator       /subscriptions/.../resourceGroups/rg-lzazu-uat-cc
User Access Administrator       /subscriptions/.../resourceGroups/rg-esb-saga-dev
Storage Blob Data Contributor   /subscriptions/.../storageAccounts/tfstatestgaccdev001
```

### State storage hardening — current posture

The state storage account is **publicly reachable** but only Entra principals with appropriate RBAC can read or write blobs. Authentication via shared key has been disabled. Hardening status:

- ✅ All backend conf files set `use_azuread_auth = true` — pipeline authenticates to the state blob via Entra (the MI's `Storage Blob Data Contributor` grant)
- ✅ `allowSharedKeyAccess = false` — managed via Terraform by `azapi_update_resource.tfstate_disable_shared_keys` in `environments/landing-zone-azure/hub/main.tf`. Idempotent on every apply.
- ⏸ Diagnostic settings shipping every blob read/write to `log-infra-{env}-cc` — recommended; verify in portal whether configured

**Implication for any other pipeline that touches `tfstatestgaccdev001`** (e.g., the CoreBanking-WebApp repo writing to `cb-webapp-dev.tfstate`): that pipeline's backend conf must also set `use_azuread_auth = true`, and its identity must hold `Storage Blob Data Contributor` on the storage account. Without both, the other pipeline cannot access state.

**To re-enable shared keys for emergency access** (e.g., a recovery scenario where the Entra path is blocked):

```bash
# Comment out the azapi_update_resource block in main.tf, then:
MSYS_NO_PATHCONV=1 az storage account update \
  --name tfstatestgaccdev001 \
  --resource-group tfstate-rg-azu-dev \
  --allow-shared-key-access true
```

This is a deliberate manual step — the hardening should be the steady state.

---

## CI/CD Pipelines

Both pipelines run on `ubuntu-latest` Microsoft-hosted agents and install Terraform inline.

### `.azuredevops/azure-pipelines-lzazu-multi-env.yml`

**Triggers**

- Branches: `dev`, `uat`, `main`
- Path filters: `environments/landing-zone-azure/hub/**`, `modules/core/**`, `modules/identity/**`, `.azuredevops/**`
- PR trigger via YAML is **disabled** (`pr: none`); use Azure Repos branch policies with build validation if you want PR plans.

**Branch → environment mapping**

| Branch | `ENV_NAME` | Variable group |
|---|---|---|
| `dev` (or PR) | `dev` | `Terraform-LandingZone-Dev` |
| `uat` | `uat` | `Terraform-LandingZone-UAT` |
| `main` | `prod` | `Terraform-LandingZone-Prod` |

**Stages**

1. **`Plan_PR`** — only on PRs targeting `dev`. Runs init/fmt/validate/plan against `dev.tfvars`, publishes `tfplan.pr.txt` for reviewers.
2. **`Plan`** — on a direct push to `dev` / `uat` / `main`. Init+plan against `${ENV_NAME}.tfvars`, publishes both `tfplan.{env}.plan` (binary) and `tfplan.{env}.txt`.
3. **`Apply`** — depends on `Plan`. Uses an **Azure DevOps Environment** (`lz-azure-${env}`) so the manual approval gate is enforced there. Downloads the binary plan artifact and runs `terraform apply` on it (no re-plan).

> Approvals are configured **on the Azure DevOps Environment**, not in YAML. To require approvers, edit the Environment under *Pipelines → Environments → lz-azure-{env} → Approvals and checks*.

### `.azuredevops/azure-pipelines-shared-monitoring.yml`

**Triggers**

- Branch: `dev` only
- Path filters: `environments/shared-monitoring/**`, `modules/monitoring/**`, this YAML

**Stages**

1. **`Plan_SharedMonitoring`** — init + plan against `global.tfvars`, publishes plan artifact.
2. **`Apply_SharedMonitoring`** — gated by `lz-azure-shared` Environment. Apply approved plan.

---

## Pipeline Variable Groups

The hub pipeline binds **two** variable groups per environment — one regular, one Key Vault-linked. The shared-monitoring pipeline binds one. Create these in *Azure DevOps → Pipelines → Library*.

### `Terraform-LandingZone-Dev` (and `-UAT`, `-Prod`) — regular group

Non-secret values only. Type: standard variable group (no KV link).

| Variable | Locked | Purpose |
|---|---|---|
| `AZURE_SUBSCRIPTION` | no | Service connection name (used by `AzureCLI@2`) — e.g., `AzureRM-landingzone-dev-sc` |
| `subscription_id` | no | Target Azure subscription GUID → `TF_VAR_subscription_id` |
| `tenant_id` | no | Entra tenant GUID → `TF_VAR_tenant_id` |
| `ado_sp_object_id` | no | Object ID of the pipeline MI (`bf89c36a-a031-4bd5-9c7f-a16cb19d2d41` in dev) → `TF_VAR_ado_sp_object_id` |
| `vm_admin_username` | no | Test VM admin (only used when `enable_windows_vm = true`) → `TF_VAR_vm_admin_username` |

### `Terraform-LandingZone-Dev-Secrets` (and `-UAT-Secrets`, `-Prod-Secrets`) — KV-linked group

True secrets only. Type: Key Vault-linked variable group, sourced from `kvt-lzazu-{env}-cc`. Setup:

1. ADO → Pipelines → Library → New variable group
2. Toggle **"Link secrets from an Azure key vault as variables"**
3. Subscription = the env's service connection; Key vault = `kvt-lzazu-{env}-cc`
4. **+ Add** each secret listed below

KV secrets must be authored manually before the variable group can link them. **Names use hyphens** (KV naming rule); the pipeline YAML maps the hyphenated KV variable name to the underscore Terraform variable name in the `env:` block.

| KV secret name | Linked variable | Used by | Notes |
|---|---|---|---|
| `vm-admin-password` | `$(vm-admin-password)` → `TF_VAR_vm_admin_password` | Hub stack — Windows VM | Only consumed when `enable_windows_vm = true` |
| `vpn-shared-key-asa` | `$(vpn-shared-key-asa)` → `TF_VAR_vpn_shared_key_asa` | Hub stack — ASA IPsec tunnel | |
| `vpn-shared-key-gcp-1` | `$(vpn-shared-key-gcp-1)` → `TF_VAR_vpn_shared_key_gcp_1` | Hub stack — GCP tunnel 1 | |
| `vpn-shared-key-gcp-2` | `$(vpn-shared-key-gcp-2)` → `TF_VAR_vpn_shared_key_gcp_2` | Hub stack — GCP tunnel 2 | |

Populate the KV secrets via:

```bash
az keyvault secret set --vault-name kvt-lzazu-dev-cc --name "vpn-shared-key-asa"   --value '<value>'
az keyvault secret set --vault-name kvt-lzazu-dev-cc --name "vpn-shared-key-gcp-1" --value '<value>'
az keyvault secret set --vault-name kvt-lzazu-dev-cc --name "vpn-shared-key-gcp-2" --value '<value>'
az keyvault secret set --vault-name kvt-lzazu-dev-cc --name "vm-admin-password"    --value '<value>'
```

Use single quotes around values that contain `$`, `#`, `!`, or `@` to prevent shell interpolation.

### `Terraform-LandingZone-SharedMonitoring`

Single regular variable group for the shared-monitoring pipeline.

| Variable | Locked | Purpose |
|---|---|---|
| `AZURE_SUBSCRIPTION` | no | Service connection name |
| `subscription_id` | no | Subscription GUID → `TF_VAR_subscription_id` |

### Identity permissions (cross-cutting)

The pipeline MI needs the following standing permissions (granted as a [bootstrap step](#bootstrap--one-time-setup)):

- `Contributor` at subscription scope — broad enough to create most resources
- `User Access Administrator` on each managed RG — needed because the hub stack creates role assignments (Saga RBAC delegation, KV Secrets User)
- `Storage Blob Data Contributor` on `tfstatestgaccdev001` — required because shared-key auth is disabled
- `Key Vault Secrets User` on each env's KV — granted **by the hub stack itself** on first apply (`module.kv_pipeline_secrets_user`); no manual step needed

---

## Local Development Workflow

> Use this for plans only. Production applies must go through the pipeline.

### One-time prerequisites for your user account

To run a plan locally you need data-plane access to the things the pipeline accesses:

| Permission | Scope | Why |
|---|---|---|
| `Storage Blob Data Reader` (or higher) | `tfstatestgaccdev001` | Read state blob (shared-key auth is disabled) |
| `Key Vault Secrets User` | `kvt-lzazu-{env}-cc` | Fetch the secrets that `TF_VAR_*` env vars need |
| `Reader` (at minimum) | The target subscription | Plan needs to read existing resource state |

A subscription Owner or Contributor likely has all of these via inheritance.

### Steps

```bash
# 1. Authenticate (uses your user account; the pipeline uses the MI)
az login
az account set --subscription <subscription_id>

# 2. Move to the stack you want to plan
cd environments/landing-zone-azure/hub

# 3. Init with the matching backend config
terraform init -backend-config=backend-dev.conf

# 4. Pull secret values from KV into shell env vars (instead of typing them by hand)
export TF_VAR_subscription_id=$(az account show --query id -o tsv)
export TF_VAR_tenant_id=$(az account show --query tenantId -o tsv)
export TF_VAR_ado_sp_object_id=bf89c36a-a031-4bd5-9c7f-a16cb19d2d41
export TF_VAR_vm_admin_username=gbc-adm-win
export TF_VAR_vm_admin_password=$(az keyvault secret show     --vault-name kvt-lzazu-dev-cc --name vm-admin-password    --query value -o tsv)
export TF_VAR_vpn_shared_key_asa=$(az keyvault secret show    --vault-name kvt-lzazu-dev-cc --name vpn-shared-key-asa   --query value -o tsv)
export TF_VAR_vpn_shared_key_gcp_1=$(az keyvault secret show  --vault-name kvt-lzazu-dev-cc --name vpn-shared-key-gcp-1 --query value -o tsv)
export TF_VAR_vpn_shared_key_gcp_2=$(az keyvault secret show  --vault-name kvt-lzazu-dev-cc --name vpn-shared-key-gcp-2 --query value -o tsv)

# 5. Plan
terraform plan -var-file=dev.tfvars -out=local.plan
```

**`terraform fmt -check` and `terraform validate`** also run in the pipeline. Run them locally before committing to avoid plan-stage failures.

---

## Adding a New Environment

To add a `prod` (or any new) environment to the hub stack:

1. Create `environments/landing-zone-azure/hub/backend-prod.conf` with a unique state key (e.g., `lzazu-prod.hub.tfstate`).
2. Create `environments/landing-zone-azure/hub/prod.tfvars` (copy from `uat.tfvars` and adjust). At minimum change:
   - `location`, `rg_name`, `vnet_name`, `vnet_address_space`, `subnets`
   - VPN names and APIPA ranges if you have a separate gateway
   - Tags (`environment = "prod"`)
3. Confirm the pipeline already wires `main → prod` (it does — see [azure-pipelines-lzazu-multi-env.yml](.azuredevops/azure-pipelines-lzazu-multi-env.yml) lines 51–54).
4. Create the **`Terraform-LandingZone-Prod`** variable group with the same variables as Dev/UAT.
5. Create the **`lz-azure-prod`** Environment in Azure DevOps and add approvers.
6. Push the branch policy: merges into `main` should require plan validation + reviewers.

---

## Naming Conventions

Observed in the existing tfvars (one source of truth — match these for new resources):

| Resource | Pattern | Example |
|---|---|---|
| Resource Group | `rg-lzazu-{env}-cc` | `rg-lzazu-dev-cc` |
| Key Vault | `kvt-lzazu-{env}-cc` | `kvt-lzazu-dev-cc` |
| VNet | `vnet-lzazu-{env}-cc` | `vnet-lzazu-dev-cc` |
| Subnet | `snet-{purpose}-{env}` (`snet-lzazu-{env}-cc-a` for the VM subnet) | `snet-cb-webapp-dev` |
| VPN Gateway | `vng-azure-gcp-{env}` | `vng-azure-gcp-dev` |
| Local Net Gateway | `lng-{remote}-{env}-{n}` | `lng-gcp-dev-1` |
| VPN Connection | `conn-azure-{remote}-{env}-{n}` | `conn-azure-gcp-dev-1` |
| Application Gateway | `appgw-{purpose}-{env}` | `appgw-snowflake-proxy-dev` |
| Log Analytics | `log-{project}-{env}-cc` | `log-cb-dev-cc` |
| App Service Plan | `gbc-{project}-asp-{env}` | `gbc-cb-asp-dev` |
| Action Group | `ag-{purpose}-{scope}` | `ag-landingzone-global` |

Standard tag set: `environment`, `ManagedBy = "Terraform-Landing-Zone"`, `owner = "DTI"`. App-specific resources also tag `project_id` and `costcenter`.

---

## Compliance Notes

- **No `apply` outside the pipeline.** All applies require an approval on the matching Environment.
- **No secrets in code.** All sensitive inputs flow from ADO Library variable groups → `TF_VAR_*` env vars.
- **Tfstate is sensitive** (it contains plain-text PSKs and admin credentials). The state storage account (`tfstatestgaccdev001`) is hardened as follows:
  - `allowSharedKeyAccess = false` — Entra-only data-plane auth; no shared-key bypass
  - `Storage Blob Data Contributor` granted to the pipeline MI and a small admin group; no broader access
  - Soft-delete 30 days (blob + container) + versioning with 60-day version retention enabled
  - Public network access is **ON** (required for Microsoft-hosted ADO agents); mitigated by Entra-only auth and diagnostic logging of every blob access
- **Saga RBAC delegation** is constrained by an ABAC condition (only role IDs in the allowlist may be assigned by the WebApp SP).
- **Cross-environment isolation** is enforced at the route table level — every environment's RT blackholes the *other* environments' CIDRs (`restricted_environment_cidrs`).
- **Diagnostic settings** are wired for ACR (`ContainerRegistryRepositoryEvents`, `ContainerRegistryLoginEvents`), App Service Plans (metrics), Key Vault (`AuditEvent`), and AppGW (`allLogs`). All flow into the project's Log Analytics workspace selected in the parent's tfvars.
- **Service Health alerting** is global per subscription via the `shared-monitoring` stack — a single Action Group + Activity Log Alert covers every region.

---

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| `Backend reinitialization required` | Backend config changed; run `terraform init -reconfigure -backend-config=backend-{env}.conf` |
| `Error acquiring the state lock` | A previous run died mid-plan. Confirm no other run is active, then `terraform force-unlock <ID>` |
| `terraform fmt -check` fails the pipeline | Run `terraform fmt -recursive` locally and commit |
| Apply fails with `Conflict` on a deleted/recreated resource | Likely a soft-deleted Key Vault / RG name collision; check Recovery Vaults / soft-deleted KVs |
| AppGW health probe showing unhealthy backends | The Kafka Proxy ACI may have restarted with a new IP and not yet re-registered its DNS A record. Wait for the container to complete its boot-time self-registration, or check the ACI logs. The FQDN TTL is 60 seconds — AppGW will pick up the new IP within one TTL cycle after the A record is updated. |
