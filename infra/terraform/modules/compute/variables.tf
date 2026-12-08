variable "name_prefix" {
  type = string
}

variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "apps_subnet_id" {
  description = "Subred delegada a Container Apps."
  type        = string
}

variable "images" {
  type = object({
    catalog = string
    booking = string
  })
}

variable "scale" {
  type = object({
    min_replicas = number
    max_replicas = number
  })
}

variable "database_urls" {
  description = "Mapa base de datos -> DATABASE_URL."
  type        = map(string)
  sensitive   = true
}

variable "registry_username" {
  type    = string
  default = ""
}

variable "registry_password" {
  type      = string
  default   = ""
  sensitive = true
}

variable "tags" {
  type = map(string)
}
