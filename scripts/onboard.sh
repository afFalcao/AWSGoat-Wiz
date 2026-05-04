#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ONBOARD_DIR="${SCRIPT_DIR}/../onboard"
TFVARS="wiz-onboard.tfvars"

usage() {
  echo "Usage:"
  echo "  $0 apply"
  echo "  $0 destroy"
}

apply_onboard() {
  cd "${ONBOARD_DIR}"
  terraform init
  terraform apply -var-file="${TFVARS}" --auto-approve
}

destroy_onboard() {
  cd "${ONBOARD_DIR}"
  terraform destroy -var-file="${TFVARS}" --auto-approve
}

main() {
  [[ $# -ne 1 ]] && usage && exit 1

  if [[ ! -d "${ONBOARD_DIR}" ]]; then
    echo "Error: directory not found: ${ONBOARD_DIR}"
    exit 1
  fi

  case "$1" in
    apply)
      apply_onboard
      ;;
    destroy)
      destroy_onboard
      ;;
    *)
      usage
      exit 1
      ;;
  esac
}

main "$@"