# Capa de cómputo: Azure Container Apps (PaaS ligero para contenedores) dentro de la VNet.
# Ejecuta las imágenes publicadas por el CI del Hito 2 en GHCR.

locals {
  use_registry_auth = var.registry_username != "" # solo si los paquetes de GHCR son privados
}

# Obligatorio para el entorno de Container Apps; también servirá para la observabilidad (Hito 5).
resource "azurerm_log_analytics_workspace" "this" {
  name                = "log-${var.name_prefix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = var.tags
}

resource "azurerm_container_app_environment" "this" {
  name                       = "cae-${var.name_prefix}"
  location                   = var.location
  resource_group_name        = var.resource_group_name
  logs_destination           = "log-analytics"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  # Integrado en la subred pública "apps"; el ingress es accesible desde Internet.
  infrastructure_subnet_id       = var.apps_subnet_id
  internal_load_balancer_enabled = false

  # Grupo que gestiona Azure para la infraestructura interna. Se fija el nombre para
  # que Terraform no detecte un cambio (deriva falsa) en cada plan.
  infrastructure_resource_group_name = "rg-${var.name_prefix}-aca-infra"

  # Perfil Consumption: pago por uso, escala a cero y entra en la cuota gratuita mensual.
  workload_profile {
    name                  = "Consumption"
    workload_profile_type = "Consumption"
  }

  tags = var.tags
}

# ---------- catalog-service ----------
resource "azurerm_container_app" "catalog" {
  name                         = "ca-${var.name_prefix}-catalog"
  container_app_environment_id = azurerm_container_app_environment.this.id
  resource_group_name          = var.resource_group_name
  revision_mode                = "Single"
  workload_profile_name        = "Consumption"
  tags                         = var.tags

  # Secretos de Container Apps: se inyectan como variables de entorno, nunca en claro.
  secret {
    name  = "database-url"
    value = var.database_urls["catalog_db"]
  }

  dynamic "secret" {
    for_each = local.use_registry_auth ? [1] : []
    content {
      name  = "ghcr-token"
      value = var.registry_password
    }
  }

  dynamic "registry" {
    for_each = local.use_registry_auth ? [1] : []
    content {
      server               = "ghcr.io"
      username             = var.registry_username
      password_secret_name = "ghcr-token"
    }
  }

  ingress {
    external_enabled           = true
    target_port                = 8000
    transport                  = "auto"
    allow_insecure_connections = false # TLS obligatorio; HTTP se redirige a HTTPS

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  template {
    min_replicas = var.scale.min_replicas
    max_replicas = var.scale.max_replicas

    container {
      name   = "catalog-service"
      image  = var.images.catalog
      cpu    = 0.25 # combinación mínima válida: 0.25 vCPU / 0.5 GiB
      memory = "0.5Gi"

      env {
        name        = "DATABASE_URL"
        secret_name = "database-url"
      }
      env {
        name  = "LOG_LEVEL"
        value = "INFO"
      }

      # Margen amplio de arranque: SQL serverless tarda ~1 min en reanudarse si estaba pausada.
      startup_probe {
        transport               = "HTTP"
        port                    = 8000
        path                    = "/health"
        interval_seconds        = 10
        failure_count_threshold = 30
      }
      liveness_probe {
        transport = "HTTP"
        port      = 8000
        path      = "/health"
      }
      readiness_probe {
        transport = "HTTP"
        port      = 8000
        path      = "/health/ready" # solo recibe tráfico si llega a la base de datos
      }
    }

    # Escala horizontal por peticiones concurrentes (temporada alta / baja).
    http_scale_rule {
      name                = "http-concurrency"
      concurrent_requests = "20"
    }
  }

  # La versión de la imagen la gestiona el pipeline de CD; Terraform solo fija la inicial.
  lifecycle {
    ignore_changes = [template[0].container[0].image]
  }
}

# ---------- booking-service ----------
resource "azurerm_container_app" "booking" {
  name                         = "ca-${var.name_prefix}-booking"
  container_app_environment_id = azurerm_container_app_environment.this.id
  resource_group_name          = var.resource_group_name
  revision_mode                = "Single"
  workload_profile_name        = "Consumption"
  tags                         = var.tags

  secret {
    name  = "database-url"
    value = var.database_urls["booking_db"]
  }

  dynamic "secret" {
    for_each = local.use_registry_auth ? [1] : []
    content {
      name  = "ghcr-token"
      value = var.registry_password
    }
  }

  dynamic "registry" {
    for_each = local.use_registry_auth ? [1] : []
    content {
      server               = "ghcr.io"
      username             = var.registry_username
      password_secret_name = "ghcr-token"
    }
  }

  ingress {
    external_enabled           = true
    target_port                = 8000
    transport                  = "auto"
    allow_insecure_connections = false

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  template {
    min_replicas = var.scale.min_replicas
    max_replicas = var.scale.max_replicas

    container {
      name   = "booking-service"
      image  = var.images.booking
      cpu    = 0.25
      memory = "0.5Gi"

      env {
        name        = "DATABASE_URL"
        secret_name = "database-url"
      }
      # Llamada booking -> catalog por HTTPS al FQDN del ingress de catalog-service.
      env {
        name  = "CATALOG_SERVICE_URL"
        value = "https://${azurerm_container_app.catalog.ingress[0].fqdn}"
      }
      # Tolera el arranque en frío de catalog-service cuando está escalado a cero.
      env {
        name  = "CATALOG_TIMEOUT_SECONDS"
        value = "30"
      }
      env {
        name  = "APP_TIMEZONE"
        value = "Europe/Madrid"
      }
      env {
        name  = "LOG_LEVEL"
        value = "INFO"
      }

      startup_probe {
        transport               = "HTTP"
        port                    = 8000
        path                    = "/health"
        interval_seconds        = 10
        failure_count_threshold = 30
      }
      liveness_probe {
        transport = "HTTP"
        port      = 8000
        path      = "/health"
      }
      readiness_probe {
        transport = "HTTP"
        port      = 8000
        path      = "/health/ready"
      }
    }

    http_scale_rule {
      name                = "http-concurrency"
      concurrent_requests = "20"
    }
  }

  # La versión de la imagen la gestiona el pipeline de CD; Terraform solo fija la inicial.
  lifecycle {
    ignore_changes = [template[0].container[0].image]
  }
}
