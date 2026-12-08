# Capa de persistencia: Azure SQL Database serverless, accesible SOLO desde la VNet.

resource "azurerm_mssql_server" "this" {
  name                         = "sql-${var.name_prefix}-${var.name_suffix}"
  resource_group_name          = var.resource_group_name
  location                     = var.location
  version                      = "12.0"
  administrator_login          = var.admin_login
  administrator_login_password = var.admin_password
  minimum_tls_version          = "1.2"

  # Sin endpoint público: solo se llega por el private endpoint de la subred "data".
  public_network_access_enabled = false

  tags = var.tags
}

# Una base de datos por microservicio (database-per-service), mismo servidor lógico.
resource "azurerm_mssql_database" "this" {
  for_each = var.databases

  name      = each.key
  server_id = azurerm_mssql_server.this.id

  # Serverless: se pausa sin uso y solo cobra cómputo mientras está activa.
  sku_name                    = "GP_S_Gen5_1"
  min_capacity                = 0.5
  auto_pause_delay_in_minutes = 60
  max_size_gb                 = 2
  storage_account_type        = "Local" # copias de seguridad LRS: más baratas
  zone_redundant              = false

  tags = var.tags
}

# ---------- Conectividad privada ----------

# Zona DNS privada: dentro de la VNet, sql-xxx.database.windows.net resuelve a la IP privada.
resource "azurerm_private_dns_zone" "sql" {
  name                = "privatelink.database.windows.net"
  resource_group_name = var.resource_group_name
  tags                = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "sql" {
  name                  = "link-${var.name_prefix}-sql"
  resource_group_name   = var.resource_group_name
  private_dns_zone_name = azurerm_private_dns_zone.sql.name
  virtual_network_id    = var.virtual_network_id
  registration_enabled  = false
  tags                  = var.tags
}

resource "azurerm_private_endpoint" "sql" {
  name                = "pe-${var.name_prefix}-sql"
  location            = var.location
  resource_group_name = var.resource_group_name
  subnet_id           = var.private_subnet_id
  tags                = var.tags

  private_service_connection {
    name                           = "psc-${var.name_prefix}-sql"
    private_connection_resource_id = azurerm_mssql_server.this.id
    subresource_names              = ["sqlServer"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "sql-dns"
    private_dns_zone_ids = [azurerm_private_dns_zone.sql.id]
  }
}
