terraform {
  required_version = ">= 1.17.0, < 2.0.0"

  required_providers {
    azurerm = {
      source = "hashicorp/azurerm"
      # 5.2.0 is the first release that updates a role assignment in place, and so the first with
      # the update timeout this module sets.
      version = ">= 5.2.0, < 6.0.0"
    }
  }
}
