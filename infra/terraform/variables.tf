# Estado ESPERADO de la infraestructura (entrada de GetExpected()).
# Cada variable tiene tipo explícito: Terraform rechaza cualquier valor que no
# respete la estructura de datos (Regla 1).

# ---------- Suscripción y ubicación ----------

variable "subscription_id" {
  description = "ID de la suscripción Azure for Students."
  type        = string
}

variable "location" {
  description = "Región de la UE permitida por la directiva 'Allowed resource deployment regions' de tu suscripción."
  type        = string
  default     = "francecentral"

  # RGPD: Terraform rechaza cualquier región de fuera de la Unión Europea.
  # Switzerland North está permitida por la suscripción, pero Suiza no pertenece a la UE.
  validation {
    condition     = contains(["francecentral", "germanywestcentral", "italynorth", "polandcentral", "spaincentral"], var.location)
    error_message = "La región debe pertenecer a la Unión Europea (RGPD)."
  }
}

variable "project" {
  description = "Nombre del proyecto (prefijo de los recursos)."
  type        = string
  default     = "rutaticket"
}

variable "environment" {
  description = "Entorno desplegado."
  type        = string
  default     = "lab"
}

variable "tags" {
  description = "Etiquetas adicionales para todos los recursos."
  type        = map(string)
  default     = {}
}

# ---------- Capa de red ----------

variable "network" {
  description = "VNet y subredes: 'apps' (pública, Container Apps) y 'data' (privada, base de datos)."
  type = object({
    address_space = string
    subnets = map(object({
      cidr                    = string
      private                 = bool # true: sin salida a Internet
      delegate_container_apps = bool # true: subred reservada al entorno de Container Apps
    }))
  })
  default = {
    address_space = "10.20.0.0/16"
    subnets = {
      apps = { cidr = "10.20.0.0/23", private = false, delegate_container_apps = true }
      data = { cidr = "10.20.2.0/27", private = true, delegate_container_apps = false }
    }
  }

  validation {
    condition     = alltrue([for k in ["apps", "data"] : contains(keys(var.network.subnets), k)])
    error_message = "Deben existir las subredes 'apps' y 'data'."
  }
}

# ---------- Capa de persistencia ----------

variable "sql_admin_login" {
  description = "Usuario administrador del servidor Azure SQL."
  type        = string
  default     = "rtadmin"
}

variable "sql_admin_password" {
  description = "Contraseña del administrador de Azure SQL. Solo en terraform.tfvars o TF_VAR_sql_admin_password."
  type        = string
  sensitive   = true # nunca se muestra en plan/apply

  validation {
    condition     = length(var.sql_admin_password) >= 12 && can(regex("^[A-Za-z0-9_-]+$", var.sql_admin_password))
    error_message = "Mínimo 12 caracteres; usa solo letras, dígitos, '_' o '-' (va dentro de una URL de conexión)."
  }
}

variable "databases" {
  description = "Bases de datos lógicas (database-per-service)."
  type        = set(string)
  default     = ["catalog_db", "booking_db"]
}

# ---------- Capa de cómputo ----------

variable "images" {
  description = "Imágenes publicadas por el CI del Hito 2 en GHCR. Mejor una etiqueta inmutable sha-<commit>."
  type = object({
    catalog = string
    booking = string
  })
  default = {
    catalog = "ghcr.io/leonelljcugr/rutaticket-catalog-service:latest"
    booking = "ghcr.io/leonelljcugr/rutaticket-booking-service:latest"
  }
}

variable "scale" {
  description = "Réplicas por microservicio. min = 0 permite escalar a cero (coste nulo sin tráfico)."
  type = object({
    min_replicas = number
    max_replicas = number
  })
  default = {
    min_replicas = 0
    max_replicas = 2
  }
}

variable "ghcr_username" {
  description = "Usuario de GitHub, solo si los paquetes de GHCR son privados."
  type        = string
  default     = ""
}

variable "ghcr_token" {
  description = "PAT con permiso read:packages, solo si los paquetes de GHCR son privados."
  type        = string
  default     = ""
  sensitive   = true
}
