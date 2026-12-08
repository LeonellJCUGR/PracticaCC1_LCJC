output "environment_id" {
  value = azurerm_container_app_environment.this.id
}

output "catalog_url" {
  value = "https://${azurerm_container_app.catalog.ingress[0].fqdn}"
}

output "booking_url" {
  value = "https://${azurerm_container_app.booking.ingress[0].fqdn}"
}
