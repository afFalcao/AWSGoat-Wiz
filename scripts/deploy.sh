#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Paths
ONBOARD_DIR="${SCRIPT_DIR}/../onboard"
MODULES_DIR="${SCRIPT_DIR}/../modules"
TFVARS="wiz-onboard.tfvars"

usage() {
  echo "Usage:"
  echo "  $0 apply"
  echo "  $0 destroy"
}

# ---------- Onboard ----------
apply_onboard() {
  echo "[+] Onboarding Wiz"
  cd "${ONBOARD_DIR}"
  terraform init
  terraform apply -var-file="${TFVARS}" --auto-approve
}

destroy_onboard() {
  echo "[-] Removing Wiz onboard"
  cd "${ONBOARD_DIR}"
  terraform destroy -var-file="${TFVARS}" --auto-approve
}

# ---------- Modules ----------
apply_module() {
  local n="$1"
  local path="${MODULES_DIR}/module-${n}"

  echo "[+] Deploying module-${n}"
  cd "${path}"
  terraform init
  terraform apply --auto-approve
}

destroy_module() {
  local n="$1"
  local path="${MODULES_DIR}/module-${n}"

  echo "[-] Destroying module-${n}"
  cd "${path}"
  terraform destroy --auto-approve
}

# ---------- Main ----------
main() {
  [[ $# -ne 1 ]] && usage && exit 1

  # Sanity checks
  [[ ! -d "${ONBOARD_DIR}" ]] && echo "Error: onboard not found" && exit 1
  [[ ! -d "${MODULES_DIR}/module-1" || ! -d "${MODULES_DIR}/module-2" ]] \
    && echo "Error: modules not found" && exit 1

  case "$1" in
    apply)
      apply_onboard
      apply_module 1
      apply_module 2
      ;;
    destroy)
      destroy_module 2
      destroy_module 1
      destroy_onboard
      ;;
    *)
      usage
      exit 1
      ;;
  esac
}

main "$@"