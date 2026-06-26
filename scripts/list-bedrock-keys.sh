#!/usr/bin/env bash
#
# list-bedrock-keys.sh — list Bedrock API keys (no secrets are shown).
#
# Lists the Bedrock service-specific credentials for one user, or across
# all IAM users if no user is given. Only metadata is returned by IAM —
# the secret key value is shown exactly once at creation time and never again.
#
# Usage:
#   ./list-bedrock-keys.sh [iam-username]
#
# Examples:
#   ./list-bedrock-keys.sh alice     # keys for alice
#   ./list-bedrock-keys.sh           # keys for every user

set -euo pipefail

SERVICE=bedrock.amazonaws.com

list_for_user() {
  local u="$1"
  aws iam list-service-specific-credentials \
    --user-name "$u" --service-name "$SERVICE" \
    --query 'ServiceSpecificCredentials[].{user:UserName,id:ServiceSpecificCredentialId,status:Status,created:CreateDate,expires:ExpirationDate}' \
    --output table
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
