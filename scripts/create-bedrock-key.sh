#!/usr/bin/env bash
#
# create-bedrock-key.sh — issue a Bedrock API key for an IAM identity.
#
# A Bedrock "long-term API key" is just an IAM service-specific credential
# for bedrock.amazonaws.com attached to an IAM user. This script creates
# (or reuses) the user, scopes it to Bedrock model invocation, and prints
# an API key the recipient uses via the AWS_BEARER_TOKEN_BEDROCK env var.
#
# Usage:
#   ./create-bedrock-key.sh <iam-username> [credential-age-days]
#
#   <iam-username>        identity to issue the key for (created if missing)
#   [credential-age-days] optional expiry in days; omit for a non-expiring key
#
# Examples:
#   ./create-bedrock-key.sh alice            # long-term key for alice
#   ./create-bedrock-key.sh bob 90           # key that expires in 90 days

set -euo pipefail

USER_NAME="${1:?Usage: $0 <iam-username> [credential-age-days]}"
AGE_DAYS="${2:-}"
POLICY_NAME="BedrockInvokeAccess"

# 1. Create the IAM user if it doesn't already exist (idempotent).
if aws iam get-user --user-name "$USER_NAME" >/dev/null 2>&1; then
  echo ">> Reusing existing IAM user: $USER_NAME"
else
  aws iam create-user --user-name "$USER_NAME" >/dev/null
  echo ">> Created IAM user: $USER_NAME"
fi

# 2. Attach a least-privilege Bedrock invoke policy (idempotent).
#    Converse/ConverseStream are authorized by bedrock:InvokeModel*.
#    Tighten "Resource" to specific model ARNs if you want to limit models.
aws iam put-user-policy --user-name "$USER_NAME" \
  --policy-name "$POLICY_NAME" \
  --policy-document '{
    "Version": "2012-10-17",
    "Statement": [{
      "Effect": "Allow",
      "Action": [
        "bedrock:InvokeModel",
        "bedrock:InvokeModelWithResponseStream",
        "bedrock:CallWithBearerToken"
      ],
      "Resource": "*"
    }]
  }'
echo ">> Attached policy $POLICY_NAME"

# 3. Issue the Bedrock API key.
AGE_ARG=()
[ -n "$AGE_DAYS" ] && AGE_ARG=(--credential-age-days "$AGE_DAYS")
RESP=$(aws iam create-service-specific-credential \
  --user-name "$USER_NAME" \
  --service-name bedrock.amazonaws.com \
  "${AGE_ARG[@]}")

API_KEY=$(echo "$RESP" | jq -r '.ServiceSpecificCredential.ServiceCredentialSecret')
ALIAS=$(echo "$RESP"   | jq -r '.ServiceSpecificCredential.ServiceCredentialAlias')
KEY_ID=$(echo "$RESP"  | jq -r '.ServiceSpecificCredential.ServiceSpecificCredentialId')

cat <<EOF

================ Bedrock API key issued ================
 identity : $USER_NAME
 alias    : $ALIAS
 key id   : $KEY_ID
 secret   : $API_KEY
========================================================

Share the secret securely. The recipient calls Bedrock with:

  export AWS_BEARER_TOKEN_BEDROCK="$API_KEY"

To revoke later:
  aws iam delete-service-specific-credential \\
    --user-name $USER_NAME --service-specific-credential-id $KEY_ID
EOF
