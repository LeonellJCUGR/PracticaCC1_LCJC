# Permisos de escritura del pipeline de CD (mínimo privilegio), solo en el grupo de la aplicación.

# Identidad creada por infra/bootstrap.
data "azurerm_user_assigned_identity" "github" {
  name                = "id-${var.project}-github"
  resource_group_name = "rg-${var.project}-tfstate"
}

resource "azurerm_role_definition" "cd" {
  name              = "${local.name_prefix}-cd-deployer"
  scope             = azurerm_resource_group.main.id
  assignable_scopes = [azurerm_resource_group.main.id]
  description       = "Actualiza las Container Apps de RutaTicket. No crea ni borra infraestructura."

  permissions {
    actions = [
      "Microsoft.App/containerApps/read",
      "Microsoft.App/containerApps/write",              # publicar una imagen nueva
      "Microsoft.App/containerApps/listSecrets/action", # lo exige "terraform plan" al leer cada app
      "Microsoft.App/managedEnvironments/join/action",  # mantener la app en su entorno
    ]
  }
}

resource "azurerm_role_assignment" "cd" {
  scope              = azurerm_resource_group.main.id
  role_definition_id = azurerm_role_definition.cd.role_definition_resource_id
  principal_id       = data.azurerm_user_assigned_identity.github.principal_id
  principal_type     = "ServicePrincipal"
}
