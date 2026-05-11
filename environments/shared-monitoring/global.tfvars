resource_group_name = "rg-global-monitoring-cc"
location            = "canadacentral"
global_location     = "global"
action_group_name   = "ag-landingzone-global"
email_addresses = [
  "kchan@generalbank.ca",
  "kgopisetty@generalbank.ca",
]

tags = {
  env       = "shared-monitoring"
  ManagedBy = "Terraform-Landing-Zone"
  owner     = "DTI"
}

