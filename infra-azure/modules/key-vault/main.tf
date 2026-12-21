# Azure equivalent of Secrets Manager: Key Vault in RBAC mode, holding the
# database password. The app reads it with its managed identity.

variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "reader_principal_id" {
  description = "The app's managed identity, given read access to secrets."
  type        = string
}

data "azurerm_client_config" "current" {}

resource "random_password" "db" {
  length  = 32
  special = false
}

resource "azurerm_key_vault" "this" {
  # Key Vault names are global, 3-24 characters.
  name                       = substr("kv-${replace(var.name, "-", "")}-${substr(md5(var.resource_group_name), 0, 4)}", 0, 24)
  location                   = var.location
  resource_group_name        = var.resource_group_name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  purge_protection_enabled   = false # true in prod; it stops you deleting the vault for 7-90 days
  soft_delete_retention_days = 7
}

# Whoever runs Terraform (the GitHub deploy identity) can write secrets.
resource "azurerm_role_assignment" "deployer" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_role_assignment" "app" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = var.reader_principal_id
}

resource "azurerm_key_vault_secret" "db_password" {
  name         = "db-password"
  value        = random_password.db.result
  key_vault_id = azurerm_key_vault.this.id
  depends_on   = [azurerm_role_assignment.deployer]
}

output "db_password" {
  value     = random_password.db.result
  sensitive = true
}
output "db_password_secret_id" { value = azurerm_key_vault_secret.db_password.versionless_id }
output "vault_id" { value = azurerm_key_vault.this.id }
