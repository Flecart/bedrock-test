#!/usr/bin/env bash
#
# list-bedrock-keys.sh — list Bedrock credentials (no secrets are shown).
#
# Lists the Bedrock service-specific credentials (bearer keys) for one user,
# or across all IAM users if no user is given. With --access-key it lists
# IAM access key pairs instead. Only metadata is returned by IAM — the secret
# is shown exactly once at creation time and never again.
#
# Usage:
#   ./list-bedrock-keys.sh [--access-key] [iam-username]
#
# Examples:
#   ./list-bedrock-keys.sh alice                 # bearer keys for alice
#   ./list-bedrock-keys.sh                       # bearer keys for every user
#   ./list-bedrock-keys.sh --access-key carol    # access keys for carol

set -euo pipefail

SERVICE=bedrock.amazonaws.com
MODE=bearer
if [ "${1:-}" = "--access-key" ]; then
  MODE=access-key
  shift
fi

list_for_user() {
  local u="$1"
  if [ "$MODE" = access-key ]; then
    aws iam list-access-keys --user-name "$u" \
      --query 'AccessKeyMetadata[].{user:UserName,id:AccessKeyId,status:Status,created:CreateDate}' \
      --output table
  else
    aws iam list-service-specific-credentials \
      --user-name "$u" --service-name "$SERVICE" \
      --query 'ServiceSpecificCredentials[].{user:UserName,id:ServiceSpecificCredentialId,status:Status,created:CreateDate,expires:ExpirationDate}' \
      --output table
  fi
}

if [ "${1:-}" ]; then
  list_for_user "$1"
else
  for u in $(aws iam list-users --query 'Users[].UserName' --output text); do
    out=$(list_for_user "$u")
    # Only print users that actually have a Bedrock key (table has >3 lines).
    [ "$(echo "$out" | wc -l)" -gt 3 ] && { echo "== $u =="; echo "$out"; }
  done
fi
