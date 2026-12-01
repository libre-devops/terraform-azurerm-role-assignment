provider "azurerm" {
  features {}

  # azurerm 5 registers no resource providers by default. Role assignments and definitions need
  # Microsoft.Authorization (registered on every subscription), and the resource group none.
  resource_providers_to_register = [
    "Microsoft.Authorization",
  ]

  storage_use_azuread = true
  use_oidc            = true
}
