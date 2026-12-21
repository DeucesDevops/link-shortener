variable "location" {
  type    = string
  default = "uksouth"
}
variable "image_tag" { type = string }
variable "acr_login_server" {
  description = "The shared registry from azure-landing-zone, e.g. acrdevopsshared.azurecr.io"
  type        = string
}
variable "acr_id" {
  description = "Resource ID of that registry, for the AcrPull role."
  type        = string
}
variable "alert_email" { type = string }
variable "base_url" {
  type    = string
  default = ""
}

locals {
  name = "links-dev"
}

resource "azurerm_resource_group" "this" {
  name     = "rg-${local.name}"
  location = var.location
  tags     = { project = "link-shortener", env = "dev", managed_by = "terraform" }
}

# The app's identity: pulls images and reads Key Vault. The Azure version of an ECS task role.
resource "azurerm_user_assigned_identity" "app" {
  name                = "id-${local.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.this.name
}

resource "azurerm_role_assignment" "acr_pull" {
  scope                = var.acr_id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.app.principal_id
}

module "network" {
  source              = "../../modules/network"
  name                = local.name
  location            = var.location
  resource_group_name = azurerm_resource_group.this.name
}

module "key_vault" {
  source              = "../../modules/key-vault"
  name                = local.name
  location            = var.location
  resource_group_name = azurerm_resource_group.this.name
  reader_principal_id = azurerm_user_assigned_identity.app.principal_id
}

module "postgres" {
  source              = "../../modules/postgres"
  name                = local.name
  location            = var.location
  resource_group_name = azurerm_resource_group.this.name
  subnet_id           = module.network.db_subnet_id
  private_dns_zone_id = module.network.postgres_dns_zone_id
  admin_password      = module.key_vault.db_password
}

module "monitoring" {
  source              = "../../modules/monitoring"
  name                = local.name
  location            = var.location
  resource_group_name = azurerm_resource_group.this.name
  alert_email         = var.alert_email
}

module "app" {
  source                     = "../../modules/container-app"
  name                       = local.name
  location                   = var.location
  resource_group_name        = azurerm_resource_group.this.name
  subnet_id                  = module.network.apps_subnet_id
  log_analytics_workspace_id = module.monitoring.workspace_id
  action_group_id            = module.monitoring.action_group_id
  identity_id                = azurerm_user_assigned_identity.app.id
  acr_login_server           = var.acr_login_server
  image_tag                  = var.image_tag
  db_host                    = module.postgres.host
  db_user                    = module.postgres.user
  db_name                    = module.postgres.database
  db_password_secret_id      = module.key_vault.db_password_secret_id
  base_url                   = var.base_url

  depends_on = [azurerm_role_assignment.acr_pull, module.key_vault]
}

output "url" { value = module.app.url }
