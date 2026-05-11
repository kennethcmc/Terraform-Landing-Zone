variable "zone_name" { type = string }
variable "records" {
  type = map(object({
    ips = list(string) # allow single or multiple IPs
    ttl = optional(number, 300)
  }))
}
variable "resource_group_name" { type = string }
variable "vnet_id" { type = string }
variable "tags" {
  type    = map(string)
  default = {}
}
