# Versiones fijadas: el mismo código produce siempre la misma infraestructura (idempotencia).
# El fichero .terraform.lock.hcl SÍ se sube a Git para fijar también las versiones exactas.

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

  # State store remoto en Azure Blob Storage (creado por infra/bootstrap).
  # Bloqueo nativo: cada operación toma un "lease" sobre el blob, así dos
  # ejecuciones simultáneas no pueden corromper el estado.
  # Configuración parcial: terraform init -backend-config=backend.hcl
  backend "azurerm" {}
}

provider "azurerm" {
  subscription_id = var.subscription_id

  features {
    resource_group {
      # Permite que "terraform destroy" borre el grupo aunque Azure haya creado dentro
      # recursos implícitos (p. ej. la NIC del private endpoint): no quedan costes ocultos.
      prevent_deletion_if_contains_resources = false
    }
  }
}
