# Identidad con la que GitHub Actions entra en Azure. Usa OIDC: no existe contraseña que guardar o robar.
# Vive en el bootstrap para que sobreviva a "terraform destroy" de la infraestructura.
resource "azurerm_user_assigned_identity" "github" {
  name                = "id-${var.project}-github"
  resource_group_name = azurerm_resource_group.tfstate.name
  location            = azurerm_resource_group.tfstate.location
  tags                = azurerm_resource_group.tfstate.tags
}

# Azure solo acepta tokens emitidos por GitHub para la rama main de este repositorio.
resource "azurerm_federated_identity_credential" "github_main" {
  name                      = "github-main"
  user_assigned_identity_id = azurerm_user_assigned_identity.github.id
  issuer                    = "https://token.actions.githubusercontent.com"
  audience                  = ["api://AzureADTokenExchange"]
  subject                   = var.github_oidc_subject
}

# Lee el estado de Terraform, sin poder modificarlo.
resource "azurerm_role_assignment" "github_state_read" {
  scope                = azurerm_storage_container.tfstate.id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = azurerm_user_assigned_identity.github.principal_id
  principal_type       = "ServicePrincipal"
}

# Lee el estado real (GetActual). Es de suscripción porque el proveedor azurerm busca
# el workspace de Log Analytics en toda la suscripción; sin esto aparecería una deriva falsa.
resource "azurerm_role_assignment" "github_reader" {
  scope                = "/subscriptions/${var.subscription_id}"
  role_definition_name = "Reader"
  principal_id         = azurerm_user_assigned_identity.github.principal_id
  principal_type       = "ServicePrincipal"
}
