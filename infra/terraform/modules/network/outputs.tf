output "vnet_id" {
  value = azurerm_virtual_network.this.id
}

output "subnet_ids" {
  description = "Mapa nombre -> ID de subred."
  value       = { for k, s in azurerm_subnet.this : k => s.id }

  # Quien use una subred la recibe ya protegida por su NSG y su tabla de rutas.
  depends_on = [
    azurerm_subnet_network_security_group_association.this,
    azurerm_subnet_route_table_association.this,
  ]
}

output "nsg_names" {
  description = "Mapa nombre de subred -> nombre de su NSG."
  value       = { for k, n in azurerm_network_security_group.this : k => n.name }
}
