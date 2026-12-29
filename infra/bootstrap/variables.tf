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

# Formato con los ID de propietario y repositorio: GitHub lo aplica a los
# repositorios creados después del 15/07/2026.
variable "github_oidc_subject" {
  description = "Subject del token OIDC de GitHub Actions: repositorio y rama autorizados."
  type        = string
  default     = "repo:LeonellJCUGR@339777455/PracticaCC1_LCJC@1427446398:ref:refs/heads/main"
}
