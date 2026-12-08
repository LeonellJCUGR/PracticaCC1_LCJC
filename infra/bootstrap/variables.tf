variable "subscription_id" {
  description = "ID de la suscripción Azure for Students (az account show --query id -o tsv)."
  type        = string
}

variable "location" {
  description = "Región de Azure. Debe estar permitida por la directiva de tu suscripción de estudiante."
  type        = string
  default     = "spaincentral"
}

variable "project" {
  description = "Prefijo de nombres."
  type        = string
  default     = "rutaticket"
}
