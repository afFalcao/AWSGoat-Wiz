#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODULES_DIR="${SCRIPT_DIR}/../modules"

usage() {
  echo "Usage:"
  echo "  $0 apply [1|2]"
  echo "  $0 destroy [1|2]"
}

apply_module() {
  local n="$1"
  local path="${MODULES_DIR}/module-${n}"

  cd "$path"
  terraform init
  terraform apply --auto-approve
}

destroy_module() {
  local n="$1"
  local path="${MODULES_DIR}/module-${n}"

  cd "$path"
  terraform destroy --auto-approve
}

main() {
  [[ $# -lt 1 || $# -gt 2 ]] && usage && exit 1

  local action="$1"
  local which="${2:-all}"

  # simple sanity check
  if [[ ! -d "${MODULES_DIR}/module-1" || ! -d "${MODULES_DIR}/module-2" ]]; then
    echo "Error: modules not found in: ${MODULES_DIR}"
    exit 1
  fi

  case "$action" in
    apply)
      if [[ "$which" == "all" ]]; then
        apply_module 1
        apply_module 2
      else
        apply_module "$which"
      fi
      ;;
    destroy)
      if [[ "$which" == "all" ]]; then
        destroy_module 1
        destroy_module 2
      else
        destroy_module "$which"
      fi
      ;;
    *)
      usage
      exit 1
      ;;
  esac
}

main "$@"