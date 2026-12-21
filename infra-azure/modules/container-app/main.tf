# Azure equivalent of the ecs-service + alb modules: a Container App with
# built-in HTTPS ingress, scaling and revisions.

variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "subnet_id" { type = string }
variable "log_analytics_workspace_id" { type = string }
variable "identity_id" { type = string }
variable "acr_login_server" { type = string }
variable "image_tag" { type = string }
variable "db_host" { type = string }
variable "db_user" { type = string }
variable "db_name" { type = string }
variable "db_password_secret_id" { type = string }
variable "min_replicas" {
  description = "0 lets dev scale to nothing when idle (first request is then slow)."
  type        = number
  default     = 0
}
variable "max_replicas" {
  type    = number
  default = 3
}
variable "action_group_id" { type = string }
variable "base_url" {
  description = "Public address used in short links. Empty on the first apply; set it to the url output afterwards."
  type        = string
  default     = ""
}

resource "azurerm_container_app_environment" "this" {
  name                       = "cae-${var.name}"
  location                   = var.location
  resource_group_name        = var.resource_group_name
  log_analytics_workspace_id = var.log_analytics_workspace_id
  infrastructure_subnet_id   = var.subnet_id

  workload_profile {
    name                  = "Consumption"
    workload_profile_type = "Consumption"
  }
}

resource "azurerm_container_app" "this" {
  name                         = "ca-${var.name}"
  container_app_environment_id = azurerm_container_app_environment.this.id
  resource_group_name          = var.resource_group_name
  revision_mode                = "Single"
  workload_profile_name        = "Consumption"

  identity {
    type         = "UserAssigned"
    identity_ids = [var.identity_id]
  }

  # Pull from the shared ACR with the app's identity (no registry password).
  registry {
    server   = var.acr_login_server
    identity = var.identity_id
  }

  # Read straight from Key Vault with the same identity.
  secret {
    name                = "db-password"
    key_vault_secret_id = var.db_password_secret_id
    identity            = var.identity_id
  }

  ingress {
    external_enabled = true
    target_port      = 8000
    transport        = "auto"
    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  template {
    min_replicas = var.min_replicas
    max_replicas = var.max_replicas

    container {
      name   = "app"
      image  = "${var.acr_login_server}/link-shortener:${var.image_tag}"
      cpu    = 0.25
      memory = "0.5Gi"

      env {
        name  = "DB_HOST"
        value = var.db_host
      }
      env {
        name  = "DB_USER"
        value = var.db_user
      }
      env {
        name  = "DB_NAME"
        value = var.db_name
      }
      env {
        name        = "DB_PASSWORD"
        secret_name = "db-password"
      }
      dynamic "env" {
        for_each = var.base_url == "" ? [] : [var.base_url]
        content {
          name  = "BASE_URL"
          value = env.value
        }
      }

      liveness_probe {
        transport = "HTTP"
        port      = 8000
        path      = "/health"
      }
      readiness_probe {
        transport = "HTTP"
        port      = 8000
        path      = "/health"
      }
    }

    http_scale_rule {
      name                = "http"
      concurrent_requests = "50"
    }
  }
}

resource "azurerm_monitor_metric_alert" "errors_5xx" {
  name                = "alert-${var.name}-5xx"
  resource_group_name = var.resource_group_name
  scopes              = [azurerm_container_app.this.id]
  description         = "The app is returning server errors."
  severity            = 2
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "Microsoft.App/containerApps"
    metric_name      = "Requests"
    aggregation      = "Total"
    operator         = "GreaterThan"
    threshold        = 5
    dimension {
      name     = "statusCodeCategory"
      operator = "Include"
      values   = ["5xx"]
    }
  }

  action {
    action_group_id = var.action_group_id
  }
}

output "url" { value = "https://${azurerm_container_app.this.ingress[0].fqdn}" }
output "id" { value = azurerm_container_app.this.id }
