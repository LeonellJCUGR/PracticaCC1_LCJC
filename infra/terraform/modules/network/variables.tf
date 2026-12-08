variable "name_prefix" {
  type = string
}

variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "address_space" {
  description = "CIDR de la VNet."
  type        = string
}

variable "subnets" {
  description = "Subredes indexadas por nombre ('apps' y 'data')."
  type = map(object({
    cidr                    = string
    private                 = bool
    delegate_container_apps = bool
  }))
}

variable "tags" {
  type = map(string)
}
