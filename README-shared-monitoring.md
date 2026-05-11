# Shared Monitoring Stack

Subscription-wide Azure Monitor alerting for General Bank of Canada's Azure landing zone. Deployed **once per subscription** — not per environment. All alerts fan out to a single Action Group that emails the operations team.

> Regulated environment. Every change goes through a pipeline with plan + manual Apply approval; nothing is `terraform apply`-d from a workstation.

---

## Table of Contents

1. [What This Stack Provisions](#what-this-stack-provisions)
2. [Alert Catalog](#alert-catalog)
3. [Repository Layout](#repository-layout)
4. [State Backend](#state-backend)
5. [CI/CD Pipeline](#cicd-pipeline)
6. [Variable Group](#variable-group)
7. [Local Development Workflow](#local-development-workflow)
8. [Adding a New Alert](#adding-a-new-alert)
9. [Troubleshooting](#troubleshooting)

---

## What This Stack Provisions

| Resource | Name | Notes |
|---|---|---|
| Resource Group | `rg-global-monitoring-cc` | Canada Central. All monitoring resources live here. |
| Action Group | `ag-landingzone-global` | Email-only, common alert schema. Recipients: `kchan@generalbank.ca`, `kgopisetty@generalbank.ca` |
| Activity Log Alerts | See [Alert Catalog](#alert-catalog) | 7 rules total — 1 Service Health + 6 compute Administrative |

---

## Alert Catalog

All alerts are scoped to the entire subscription (`/subscriptions/<id>`) and fire against the `ag-landingzone-global` Action Group.

### Service Health

| Alert name | Category | Resource type | Fires when |
|---|---|---|---|
| `ala-servicehealth-all` | `ServiceHealth` | All | Any Azure Service Health incident — outages, planned maintenance, health advisories |

### Compute Administrative (restart / deploy / update events)

Administrative alerts fire when Azure records a write or action operation on a resource — this includes restarts, re-deployments, scaling events, configuration changes, and deletions.

| Alert name | Category | Resource type monitored |
|---|---|---|
| `ala-activity-Microsoft.Web-sites` | `Administrative` | `Microsoft.Web/sites` (App Services / Web Apps) |
| `ala-activity-Microsoft.ContainerInstance-containerGroups` | `Administrative` | `Microsoft.ContainerInstance/containerGroups` (ACI) |
| `ala-activity-Microsoft.App-containerApps` | `Administrative` | `Microsoft.App/containerApps` (Azure Container Apps) |
| `ala-activity-Microsoft.Compute-virtualMachines` | `Administrative` | `Microsoft.Compute/virtualMachines` |
| `ala-activity-Microsoft.DurableTask-schedulers` | `Administrative` | `Microsoft.DurableTask/schedulers` |
| `ala-activity-Microsoft.Network-applicationGateways` | `Administrative` | `Microsoft.Network/applicationGateways` |

> **Note on alert volume:** Administrative alerts fire on *any* management-plane write, including Terraform applies. If you apply the hub stack frequently you will receive notifications on Application Gateway and VM events. This is by design — for a regulated bank, all infrastructure changes should be visible. Alert fatigue can be addressed by adding suppression rules or splitting to different action groups with different recipients.

---

## Repository Layout

```
environments/shared-monitoring/
├── backend-shared.conf    # Remote state config
├── global.tfvars          # Variable values (non-secret)
├── main.tf                # Composition root
├── providers.tf           # azurerm provider + remote backend
├── variables.tf           # All inputs
└── versions.tf            # Required versions (terraform >= 1.6.0, azurerm ~> 4.0)

modules/monitoring/
├── action-group/          # azurerm_monitor_action_group (email receiver)
└── activity-log-alerts/   # azurerm_monitor_activity_log_alert (generic, category + resource_type)
```

**Provider / version requirements:**

```hcl
terraform >= 1.6.0
azurerm   ~> 4.0
```

No `azapi` dependency (unlike the hub stack).

---

## State Backend

```
Resource Group:   tfstate-rg-azu-dev
Storage Account:  tfstatestgaccdev001
Container:        tfstate
State key:        shared-monitoring.tfstate
Auth:             use_azuread_auth = true (Entra-only; shared-key auth is disabled)
```

The pipeline identity must hold `Storage Blob Data Contributor` on `tfstatestgaccdev001` — see the [bootstrap section in the root README](README.md#bootstrap--one-time-setup).

---

## CI/CD Pipeline

**File:** [.azuredevops/azure-pipelines-shared-monitoring.yml](../../.azuredevops/azure-pipelines-shared-monitoring.yml)

**Triggers:**
- Branch: `dev` only
- Path filters: `environments/shared-monitoring/**`, `modules/monitoring/**`, the pipeline YAML itself

**Variable group:** `Terraform-LandingZone-SharedMonitoring` (see [Variable Group](#variable-group))

**Stages:**

| Stage | What it does | Gate |
|---|---|---|
| `Plan_SharedMonitoring` | `terraform init` + `plan` against `global.tfvars`; publishes plan artifact | None — runs automatically on push |
| `Apply_SharedMonitoring` | Downloads approved plan artifact; `terraform apply` | Manual approval on the `lz-azure-shared` ADO Environment |

Approvals are configured on the **ADO Environment** (`lz-azure-shared`), not in YAML. To add or change approvers: ADO → Pipelines → Environments → `lz-azure-shared` → Approvals and checks.

---

## Variable Group

Create in ADO → Pipelines → Library. Type: **standard** (no Key Vault link needed — no secrets required for this stack).

**Group name:** `Terraform-LandingZone-SharedMonitoring`

| Variable | Locked | Value | Purpose |
|---|---|---|---|
| `AZURE_SUBSCRIPTION` | no | `AzureRM-landingzone-dev-sc` | Service connection name for `AzureCLI@2` |
| `subscription_id` | no | `<azure subscription guid>` | `TF_VAR_subscription_id` — scope for all alert rules |

No secrets. The `email_addresses` list is in `global.tfvars` (not a secret — it's an ops distribution list).

---

## Local Development Workflow

> Use this for plans only. Applies must go through the pipeline.

```bash
# 1. Authenticate
az login
az account set --subscription <subscription_id>

# 2. Move to the stack
cd environments/shared-monitoring

# 3. Init
terraform init -backend-config=backend-shared.conf

# 4. Set env vars
export TF_VAR_subscription_id=$(az account show --query id -o tsv)

# 5. Plan
terraform plan -var-file=global.tfvars -out=local.plan
```

Your user account needs `Storage Blob Data Reader` (or higher) on `tfstatestgaccdev001` to read the state blob — shared-key auth is disabled.

---

## Adding a New Alert

### Add a new compute resource type

Edit the `compute_resource_types` local in [main.tf](main.tf) and add the resource provider string:

```hcl
locals {
  compute_resource_types = [
    "Microsoft.Web/sites",
    "Microsoft.ContainerInstance/containerGroups",
    "Microsoft.App/containerApps",
    "Microsoft.Compute/virtualMachines",
    "Microsoft.DurableTask/schedulers",
    "Microsoft.Network/applicationGateways",
    "Microsoft.Sql/servers",   # ← new entry
  ]
}
```

The `for_each` loop automatically creates a new alert rule named `ala-activity-Microsoft.Sql-servers`. No other code changes needed.

### Add a fundamentally different alert type

For alerts that don't fit the Administrative-category pattern (e.g., a `Security` category alert, or a resource-health alert), add a new `module` block directly in `main.tf`:

```hcl
module "security_alert" {
  source              = "../../modules/monitoring/activity-log-alerts"
  resource_group_name = local.monitoring_rg_name
  subscription_id     = var.subscription_id
  action_group_id     = module.action_group.id
  location            = var.global_location

  rule_name     = "ala-security-all"
  description   = "Alert on Security category events."
  category      = "Security"
  resource_type = null   # all resource types

  tags = var.tags
}
```

Available `category` values (from Azure Activity Log): `Administrative`, `ServiceHealth`, `Alert`, `Autoscale`, `Policy`, `Recommendation`, `Security`, `ResourceHealth`.

### Add a second email recipient

Modify the `action-group` module to support multiple email receivers, then add the new address. Alternatively, create a second Action Group and wire specific alerts to it for tiered notification routing (e.g., critical-only alerts → on-call pager; informational → team email).

---

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| `Backend reinitialization required` | Backend config changed; run `terraform init -reconfigure -backend-config=backend-shared.conf` |
| `AuthorizationPermissionMismatch` on `terraform init` | Pipeline identity lacks `Storage Blob Data Contributor` on `tfstatestgaccdev001` |
| Plan succeeds but Apply says resource already exists | A previous partial apply created some resources; import them or run `terraform refresh` |
| Getting too many alert emails on Terraform applies | Expected — Administrative alerts fire on management-plane writes. Consider suppression rules or a separate low-priority action group for infrastructure-owner recipients |
| Alert rule shows as disabled in portal | Check `enabled = true` is set (default in module) and the Action Group is not disabled |
