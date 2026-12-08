# RutaTicket - Hito 3: infraestructura en Azure declarada como código.
#
# Mapa de recursos (Regla 3): tres módulos con dependencias explícitas.
# Terraform construye con ellos un grafo (DAG): crea en orden red -> base de datos
# -> cómputo, y "terraform destroy" lo recorre en orden inverso.
#
#   Internet --HTTPS--> [snet-apps: Container Apps] --TCP 1433--> [snet-data: private endpoint SQL]

locals {
  name_prefix = "${var.project}-${var.environment}" # rutaticket-lab

  tags = merge({
    project     = var.project
    environment = var.environment
    hito        = "3"
    managed_by  = "terraform"
  }, var.tags)
}

# Sufijo para los nombres que deben ser únicos en todo Azure (servidor SQL).
resource "random_string" "suffix" {
  length  = 5
  upper   = false
  special = false
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${local.name_prefix}"
  location = var.location
  tags     = local.tags
}

module "network" {
  source = "./modules/network"

  name_prefix         = local.name_prefix
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = var.network.address_space
  subnets             = var.network.subnets
  tags                = local.tags
}

module "database" {
  source = "./modules/database"

  name_prefix         = local.name_prefix
  name_suffix         = random_string.suffix.result
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  admin_login         = var.sql_admin_login
  admin_password      = var.sql_admin_password
  databases           = var.databases
  private_subnet_id   = module.network.subnet_ids["data"]
  virtual_network_id  = module.network.vnet_id
  tags                = local.tags
}

module "compute" {
  source = "./modules/compute"

  name_prefix         = local.name_prefix
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  apps_subnet_id      = module.network.subnet_ids["apps"]
  images              = var.images
  scale               = var.scale
  database_urls       = module.database.connection_urls
  registry_username   = var.ghcr_username
  registry_password   = var.ghcr_token
  tags                = local.tags
}
