# Salidas: representación del estado real tras aplicar (salida de Reconcile()).

output "resource_group_name" {
  description = "Grupo de recursos de la infraestructura."
  value       = azurerm_resource_group.main.name
}

output "vnet_id" {
  description = "ID de la VNet."
  value       = module.network.vnet_id
}

output "subnet_ids" {
  description = "Subredes creadas (pública 'apps' y privada 'data')."
  value       = module.network.subnet_ids
}

output "nsg_names" {
  description = "Grupos de seguridad por subred. 'data' es el objetivo del experimento de drift."
  value       = module.network.nsg_names
}

output "sql_server_fqdn" {
  description = "FQDN del servidor SQL (resuelve a IP privada dentro de la VNet)."
  value       = module.database.server_fqdn
}

output "catalog_url" {
  description = "URL pública de catalog-service (Swagger en /docs)."
  value       = module.compute.catalog_url
}

output "booking_url" {
  description = "URL pública de booking-service (Swagger en /docs)."
  value       = module.compute.booking_url
}
