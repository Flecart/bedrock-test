#!/usr/bin/env bash
#
# revoke-bedrock-key.sh — revoke (delete) Bedrock API keys for a user.
#
# Deletes a specific key by id, or every Bedrock key for the user if no id
# is given. Deletion is immediate and irreversible — the key stops working
# at once. The IAM user and its policy are left intact.
#
# Usage:
#   ./revoke-bedrock-key.sh <iam-username> [credential-id]
#
# Examples:
#   ./revoke-bedrock-key.sh alice ACCAEXAMPLE123EXAMPLE   # one key
#   ./revoke-bedrock-key.sh alice                          # all of alice's keys

set -euo pipefail

USER_NAME="${1:?Usage: $0 <iam-username> [credential-id]}"
CRED_ID="${2:-}"
SERVICE=bedrock.amazonaws.com

revoke() {
  local id="$1"
  aws iam delete-service-specific-credential \
    --user-name "$USER_NAME" --service-specific-credential-id "$id"
  echo ">> Revoked $id"
}

if [ -n "$CRED_ID" ]; then
  revoke "$CRED_ID"
else
  ids=$(aws iam list-service-specific-credentials \
    --user-name "$USER_NAME" --service-name "$SERVICE" \
    --query 'ServiceSpecificCredentials[].ServiceSpecificCredentialId' --output text)
  if [ -z "$ids" ]; then
    echo "No Bedrock keys found for $USER_NAME."
    exit 0
  fi
  for id in $ids; do revoke "$id"; done
fi
