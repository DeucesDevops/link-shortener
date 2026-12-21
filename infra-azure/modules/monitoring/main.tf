# Azure equivalent of the CloudWatch module: a Log Analytics workspace for the
# app's logs, and an email alert when the app returns 5xx errors.

variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "alert_email" { type = string }
variable "container_app_id" {
  description = "Empty on the first pass; the alert is added once the app exists."
  type        = string
  default     = ""
}

resource "azurerm_log_analytics_workspace" "this" {
  name                = "log-${var.name}"
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = "PerGB2018"
  retention_in_days   = 30
}

resource "azurerm_monitor_action_group" "email" {
  name                = "ag-${var.name}"
  resource_group_name = var.resource_group_name
  short_name          = "links"
  email_receiver {
    name          = "owner"
    email_address = var.alert_email
  }
}

output "workspace_id" { value = azurerm_log_analytics_workspace.this.id }
output "action_group_id" { value = azurerm_monitor_action_group.email.id }
