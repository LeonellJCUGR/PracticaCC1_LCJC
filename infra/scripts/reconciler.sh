#!/usr/bin/env bash
# Controlador del Reconciler Pattern (Tema 4) implementado sobre Terraform.
# Cada función equivale a un método de la interfaz Reconciler del tema:
#   expected  -> GetExpected()  lee y valida el estado deseado (.tf + .tfvars)
#   actual    -> GetActual()    audita el estado real consultando las APIs de Azure
#   reconcile -> Reconcile()    calcula el diff, lo aplica y verifica (Regla 4)
#   destroy   -> Destroy()      destruye recorriendo el grafo en orden inverso
#   loop      -> bucle de control: expected + actual + reconcile cada N segundos
#
# Uso: ./infra/scripts/reconciler.sh {expected|actual|reconcile|destroy|loop [segundos]}
# Las trazas se guardan en docs/hito3/trazas/ como evidencia.

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
TF_DIR="$ROOT_DIR/infra/terraform"
TRACE_DIR="$ROOT_DIR/docs/hito3/trazas"
STAMP="$(date +%Y%m%d-%H%M%S)"

mkdir -p "$TRACE_DIR"
cd "$TF_DIR"

get_expected() {
  echo "== GetExpected(): estado deseado declarado en código =="
  terraform fmt -check -recursive
  terraform validate -no-color | tee "$TRACE_DIR/$STAMP-get-expected.txt"
}

get_actual() {
  echo "== GetActual(): auditoría del estado real (refresh, sin cambios) =="
  terraform plan -refresh-only -input=false -no-color | tee "$TRACE_DIR/$STAMP-get-actual.txt"
}

reconcile() {
  echo "== Reconcile(): diff entre estado deseado y real =="
  # -detailed-exitcode: 0 = sin cambios, 1 = error, 2 = hay deriva que corregir.
  set +e
  terraform plan -input=false -detailed-exitcode -out=tfplan -no-color | tee "$TRACE_DIR/$STAMP-reconcile-plan.txt"
  local rc=${PIPESTATUS[0]} # se lee justo tras la tubería, antes de otro comando
  set -e

  case "$rc" in
    0) echo "Sin deriva: la reconciliación actúa como auditoría implícita."; return 0 ;;
    1) echo "ERROR: el plan ha fallado." >&2; return 1 ;;
  esac

  # El plan guardado es inmutable: si el estado cambia entre plan y apply, Terraform lo rechaza.
  terraform apply -input=false -no-color tfplan | tee "$TRACE_DIR/$STAMP-reconcile-apply.txt"
  rm -f tfplan

  # Regla 4: el estado real debe coincidir con el esperado o se produce un error.
  if terraform plan -input=false -detailed-exitcode -no-color > "$TRACE_DIR/$STAMP-reconcile-verify.txt"; then
    echo "OK: estado real = estado esperado."
  else
    echo "ERROR: tras reconciliar sigue habiendo diferencias." >&2
    return 1
  fi
}

destroy() {
  echo "== Destroy(): destrucción en orden inverso al de creación =="
  terraform plan -destroy -input=false -out=destroy.tfplan -no-color | tee "$TRACE_DIR/$STAMP-destroy-plan.txt"
  read -r -p "Escribe 'destroy' para confirmar: " answer
  [[ "$answer" == "destroy" ]] || { echo "Cancelado."; rm -f destroy.tfplan; return 0; }
  terraform apply -input=false -no-color destroy.tfplan | tee "$TRACE_DIR/$STAMP-destroy-apply.txt"
  rm -f destroy.tfplan
}

control_loop() {
  local interval="${1:-300}"
  echo "Bucle de control cada ${interval}s (Ctrl+C para salir)."
  while true; do
    STAMP="$(date +%Y%m%d-%H%M%S)"
    get_expected && reconcile || echo "Iteración con error; se reintenta en el siguiente ciclo." >&2
    sleep "$interval"
  done
}

case "${1:-}" in
  expected)  get_expected ;;
  actual)    get_actual ;;
  reconcile) get_expected && reconcile ;;
  destroy)   destroy ;;
  loop)      control_loop "${2:-300}" ;;
  *) echo "Uso: $0 {expected|actual|reconcile|destroy|loop [segundos]}" >&2; exit 2 ;;
esac
