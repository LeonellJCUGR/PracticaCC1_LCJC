# Capa de red: VNet, subred pública (apps) y privada (data), tablas de rutas y NSG.
# Todos los recursos por subred se generan iterando el mismo mapa (Regla 3).

locals {
  apps_cidr = var.subnets["apps"].cidr
  data_cidr = var.subnets["data"].cidr

  # Reglas de mínimo privilegio por subred. Las reglas se declaran dentro del NSG
  # (no como recursos sueltos), así Terraform es dueño de TODO el conjunto: una regla
  # añadida o modificada a mano en el portal aparece como deriva en "terraform plan".
  nsg_rules = {
    apps = [
      # Clientes -> ingress HTTPS de Container Apps.
      { name = "Allow-HTTPS-Internet", priority = 100, direction = "Inbound", access = "Allow", protocol = "Tcp", source = "Internet", destination = local.apps_cidr, port = "443" },
      # HTTP solo para que el ingress redirija a HTTPS.
      { name = "Allow-HTTP-Redirect", priority = 110, direction = "Inbound", access = "Allow", protocol = "Tcp", source = "Internet", destination = local.apps_cidr, port = "80" },
      # Sondas del balanceador de Azure (requisito de Container Apps con workload profiles).
      { name = "Allow-AzureLB-Probes", priority = 120, direction = "Inbound", access = "Allow", protocol = "Tcp", source = "AzureLoadBalancer", destination = local.apps_cidr, port = "30000-32767" },
      # Cualquier otro tráfico desde Internet queda bloqueado (SSH, RDP, etc.).
      { name = "Deny-Internet-Inbound", priority = 4000, direction = "Inbound", access = "Deny", protocol = "*", source = "Internet", destination = "*", port = "*" },
    ]
    data = [
      # Solo la subred de las apps puede hablar con SQL, y solo por el puerto 1433.
      { name = "Allow-SQL-From-Apps", priority = 100, direction = "Inbound", access = "Allow", protocol = "Tcp", source = local.apps_cidr, destination = local.data_cidr, port = "1433" },
      { name = "Deny-All-Inbound", priority = 4000, direction = "Inbound", access = "Deny", protocol = "*", source = "*", destination = "*", port = "*" },
      # La subred de datos nunca inicia conexiones hacia Internet.
      { name = "Deny-Internet-Outbound", priority = 4000, direction = "Outbound", access = "Deny", protocol = "*", source = "*", destination = "Internet", port = "*" },
    ]
  }
}

resource "azurerm_virtual_network" "this" {
  name                = "vnet-${var.name_prefix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  address_space       = [var.address_space]
  tags                = var.tags
}

resource "azurerm_subnet" "this" {
  for_each = var.subnets

  name                 = "snet-${each.key}"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = [each.value.cidr]

  # Subred privada: sin salida implícita a Internet.
  default_outbound_access_enabled = !each.value.private

  # Aplica NSG y rutas también al tráfico del private endpoint de SQL.
  private_endpoint_network_policies = each.value.private ? "Enabled" : "Disabled"

  # Container Apps exige una subred delegada en exclusiva. La acción se declara
  # explícitamente porque Azure la añade sola y, si no, aparecería como deriva falsa.
  dynamic "delegation" {
    for_each = each.value.delegate_container_apps ? [1] : []
    content {
      name = "container-apps"
      service_delegation {
        name    = "Microsoft.App/environments"
        actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
      }
    }
  }
}

# ---------- Tablas de rutas ----------
# Pública: salida a Internet. Privada: ruta por defecto a "None" (tráfico descartado).
resource "azurerm_route_table" "this" {
  for_each = var.subnets

  name                          = "rt-${var.name_prefix}-${each.key}"
  location                      = var.location
  resource_group_name           = var.resource_group_name
  bgp_route_propagation_enabled = false
  tags                          = var.tags

  route {
    name           = each.value.private ? "default-blackhole" : "default-internet"
    address_prefix = "0.0.0.0/0"
    next_hop_type  = each.value.private ? "None" : "Internet"
  }
}

resource "azurerm_subnet_route_table_association" "this" {
  for_each = var.subnets

  subnet_id      = azurerm_subnet.this[each.key].id
  route_table_id = azurerm_route_table.this[each.key].id
}

# ---------- Grupos de seguridad (NSG) ----------
resource "azurerm_network_security_group" "this" {
  for_each = var.subnets

  name                = "nsg-${var.name_prefix}-${each.key}"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags

  dynamic "security_rule" {
    for_each = local.nsg_rules[each.key]
    content {
      name                       = security_rule.value.name
      priority                   = security_rule.value.priority
      direction                  = security_rule.value.direction
      access                     = security_rule.value.access
      protocol                   = security_rule.value.protocol
      source_port_range          = "*"
      destination_port_range     = security_rule.value.port
      source_address_prefix      = security_rule.value.source
      destination_address_prefix = security_rule.value.destination
    }
  }
}

resource "azurerm_subnet_network_security_group_association" "this" {
  for_each = var.subnets

  subnet_id                 = azurerm_subnet.this[each.key].id
  network_security_group_id = azurerm_network_security_group.this[each.key].id
}
