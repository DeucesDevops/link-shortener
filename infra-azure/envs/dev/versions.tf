terraform {
  required_version = ">= 1.10"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # State in the storage account made by azure-landing-zone/bootstrap.
  # The rest comes from -backend-config in the workflow (or a local backend.hcl).
  backend "azurerm" {
    key              = "link-shortener/dev.tfstate"
    use_azuread_auth = true
  }
}

provider "azurerm" {
  features {}
  # Subscription, tenant and client IDs come from ARM_* environment variables,
  # and ARM_USE_OIDC=true in GitHub Actions. No client secret anywhere.
  storage_use_azuread = true
}
