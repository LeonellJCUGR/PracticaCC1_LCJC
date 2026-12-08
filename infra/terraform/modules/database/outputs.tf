output "server_fqdn" {
  value = azurerm_mssql_server.this.fully_qualified_domain_name
}

# Cadena SQLAlchemy por base de datos (mismo formato que DATABASE_URL en compose).
# Sensible: incluye la contraseña; solo viaja al secreto de cada Container App.
output "connection_urls" {
  description = "Mapa base de datos -> DATABASE_URL."
  sensitive   = true
  value = {
    for db in var.databases : db => format(
      "mssql+pyodbc://%s:%s@%s:1433/%s?driver=ODBC+Driver+18+for+SQL+Server&Encrypt=yes&TrustServerCertificate=no",
      var.admin_login,
      urlencode(var.admin_password),
      azurerm_mssql_server.this.fully_qualified_domain_name,
      db,
    )
  }

  # Las apps solo deben conectar cuando la ruta privada ya existe.
  depends_on = [azurerm_private_endpoint.sql, azurerm_private_dns_zone_virtual_network_link.sql]
}
