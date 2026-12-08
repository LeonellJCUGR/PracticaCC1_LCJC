# Identidad con la que se ha hecho "az login": recibirá permisos sobre el estado.
data "azurerm_client_config" "current" {}

# El nombre de una Storage Account es global en Azure: se añade un sufijo aleatorio.
resource "random_string" "suffix" {
  length  = 5
  upper   = false
  special = false
}

# Grupo de recursos separado: "terraform destroy" de la infraestructura no borra el estado.
resource "azurerm_resource_group" "tfstate" {
  name     = "rg-${var.project}-tfstate"
  location = var.location

  tags = {
    project    = var.project
    purpose    = "terraform-state"
    managed_by = "terraform-bootstrap"
  }
}

resource "azurerm_storage_account" "tfstate" {
  name                     = "sttf${var.project}${random_string.suffix.result}"
  resource_group_name      = azurerm_resource_group.tfstate.name
  location                 = azurerm_resource_group.tfstate.location
  account_kind             = "StorageV2"
  account_tier             = "Standard"
  account_replication_type = "LRS" # la opción más barata; suficiente para un laboratorio

  # Seguridad del estado (contiene datos sensibles como la contraseña de SQL).
  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false # ningún blob puede ser público
  default_to_oauth_authentication = true  # el portal usa Entra ID en lugar de claves

  blob_properties {
    # Cada escritura del estado crea una VERSIÓN nueva: historial inmutable (Regla 2).
    versioning_enabled = true

    # Papelera de 7 días por si se borra el estado por error.
    delete_retention_policy {
      days = 7
    }
    container_delete_retention_policy {
      days = 7
    }
  }

  tags = azurerm_resource_group.tfstate.tags
}

resource "azurerm_storage_container" "tfstate" {
  name                  = "tfstate"
  storage_account_id    = azurerm_storage_account.tfstate.id
  container_access_type = "private"
}

# El backend se autentica con Entra ID (use_azuread_auth): sin claves de acceso en el código.
resource "azurerm_role_assignment" "state_access" {
  scope                = azurerm_storage_account.tfstate.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}
