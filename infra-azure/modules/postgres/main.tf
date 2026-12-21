# Azure equivalent of the AWS rds module: PostgreSQL Flexible Server, private only.

variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "subnet_id" { type = string }
variable "private_dns_zone_id" { type = string }
variable "admin_password" {
  type      = string
  sensitive = true
}
variable "sku_name" {
  description = "B_Standard_B1ms is the cheapest burstable size, fine for dev."
  type        = string
  default     = "B_Standard_B1ms"
}
variable "high_availability" {
  description = "Zone-redundant standby, the Multi-AZ equivalent. Needs a General Purpose SKU."
  type        = bool
  default     = false
}

resource "azurerm_postgresql_flexible_server" "this" {
  name                          = "psql-${var.name}"
  location                      = var.location
  resource_group_name           = var.resource_group_name
  version                       = "16"
  sku_name                      = var.sku_name
  storage_mb                    = 32768
  backup_retention_days         = 7
  delegated_subnet_id           = var.subnet_id
  private_dns_zone_id           = var.private_dns_zone_id
  public_network_access_enabled = false
  administrator_login           = "links"
  administrator_password        = var.admin_password

  dynamic "high_availability" {
    for_each = var.high_availability ? [1] : []
    content {
      mode = "ZoneRedundant"
    }
  }

  lifecycle {
    # Azure picks a zone on create; don't fight it afterwards.
    ignore_changes = [zone, high_availability[0].standby_availability_zone]
  }
}

resource "azurerm_postgresql_flexible_server_database" "links" {
  name      = "links"
  server_id = azurerm_postgresql_flexible_server.this.id
  charset   = "UTF8"
  collation = "en_US.utf8"
}

output "host" { value = azurerm_postgresql_flexible_server.this.fqdn }
output "user" { value = azurerm_postgresql_flexible_server.this.administrator_login }
output "database" { value = azurerm_postgresql_flexible_server_database.links.name }
output "server_id" { value = azurerm_postgresql_flexible_server.this.id }
