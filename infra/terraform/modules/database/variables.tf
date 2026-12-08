variable "name_prefix" {
  type = string
}

variable "name_suffix" {
  description = "Sufijo aleatorio: el nombre del servidor SQL es único en todo Azure."
  type        = string
}

variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "admin_login" {
  type = string
}

variable "admin_password" {
  type      = string
  sensitive = true
}

variable "databases" {
  description = "Nombres de las bases de datos a crear."
  type        = set(string)
}

variable "private_subnet_id" {
  description = "Subred privada donde se publica el private endpoint."
  type        = string
}

variable "virtual_network_id" {
  description = "VNet enlazada a la zona DNS privada."
  type        = string
}

variable "tags" {
  type = map(string)
}
