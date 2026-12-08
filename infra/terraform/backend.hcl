# Ubicación del estado remoto. No contiene secretos (el acceso es por Entra ID).
# Sustituye el nombre de la Storage Account por la salida "backend_hcl" del bootstrap.
resource_group_name  = "rg-rutaticket-tfstate"
storage_account_name = "sttfrutaticket8as9t"
container_name       = "tfstate"
key                  = "rutaticket/hito3.tfstate"
use_azuread_auth     = true
