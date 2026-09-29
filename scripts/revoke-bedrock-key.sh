#!/usr/bin/env bash
#
# revoke-bedrock-key.sh — revoke (delete) Bedrock credentials for a user.
#
# Deletes a specific key by id, or every key of the chosen type for the user
# if no id is given. Deletion is immediate and irreversible — the key stops
# working at once. The IAM user and its policy are left intact.
#
# By default this revokes bearer keys (Bedrock API keys). With --access-key
# it revokes IAM access key pairs instead.
#
# Usage:
#   ./revoke-bedrock-key.sh [--access-key] <iam-username> [credential-id]
#
# Examples:
#   ./revoke-bedrock-key.sh alice ACCAEXAMPLE123EXAMPLE              # one bearer key
#   ./revoke-bedrock-key.sh alice                                     # all of alice's bearer keys
#   ./revoke-bedrock-key.sh --access-key carol AKIAEXAMPLE123EXAMPLE  # one access key
#   ./revoke-bedrock-key.sh --access-key carol                        # all of carol's access keys

set -euo pipefail

MODE=bearer
if [ "${1:-}" = "--access-key" ]; then
  MODE=access-key
  shift
fi
USER_NAME="${1:?Usage: $0 [--access-key] <iam-username> [credential-id]}"
CRED_ID="${2:-}"
SERVICE=bedrock.amazonaws.com

revoke() {
  local id="$1"
  if [ "$MODE" = access-key ]; then
    aws iam delete-access-key --user-name "$USER_NAME" --access-key-id "$id"
  else
    aws iam delete-service-specific-credential \
      --user-name "$USER_NAME" --service-specific-credential-id "$id"
  fi
  echo ">> Revoked $id"
}

if [ -n "$CRED_ID" ]; then
  revoke "$CRED_ID"
else
  if [ "$MODE" = access-key ]; then
    ids=$(aws iam list-access-keys --user-name "$USER_NAME" \
      --query 'AccessKeyMetadata[].AccessKeyId' --output text)
  else
    ids=$(aws iam list-service-specific-credentials \
      --user-name "$USER_NAME" --service-name "$SERVICE" \
      --query 'ServiceSpecificCredentials[].ServiceSpecificCredentialId' --output text)
  fi
  if [ -z "$ids" ]; then
    echo "No $MODE keys found for $USER_NAME."
    exit 0
  fi
  for id in $ids; do revoke "$id"; done
fi
