#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ONBOARD_DIR="${SCRIPT_DIR}/../onboard"
TFVARS="wiz-onboard.tfvars"
SECRET_NAME="wiz/service-account"

usage() {
  echo "Usage:"
  echo "  $0 apply"
  echo "  $0 destroy"
}

load_secrets() {
  echo "Loading secrets from AWS Secrets Manager..."

  SECRET=$(aws secretsmanager get-secret-value \
    --secret-id "${SECRET_NAME}" \
    --query SecretString \
    --output text)

  export TF_VAR_wiz_url=$(echo "$SECRET" | jq -r '.wiz_url')
  export TF_VAR_wiz_auth_client_id=$(echo "$SECRET" | jq -r '.wiz_auth_client_id')
  export TF_VAR_wiz_auth_client_secret=$(echo "$SECRET" | jq -r '.wiz_auth_client_secret')
  export TF_VAR_wiz_aws_account_id=$(echo "$SECRET" | jq -r '.wiz_aws_account_id')
  export TF_VAR_wiz_external_id=$(echo "$SECRET" | jq -r '.wiz_external_id')
}

apply_onboard() {
  cd "${ONBOARD_DIR}"
  load_secrets
  terraform init
  terraform apply -var-file="${TFVARS}" --auto-approve
}

destroy_onboard() {
  cd "${ONBOARD_DIR}"
  load_secrets
  terraform init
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