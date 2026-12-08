# Bootstrap del "state store" remoto.
# Se ejecuta UNA sola vez y con estado LOCAL: crea el almacén donde se guardará
# el estado de la infraestructura principal (problema del huevo y la gallina).

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.40"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
}
