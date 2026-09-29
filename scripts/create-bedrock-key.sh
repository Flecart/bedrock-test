#!/usr/bin/env bash
#
# create-bedrock-key.sh — issue Bedrock credentials for an IAM identity.
#
# Creates (or reuses) an IAM user, scopes it to Bedrock model invocation
# only, and issues one of two credential types:
#
#   bearer (default)  a Bedrock "long-term API key" — an IAM service-specific
#                     credential for bedrock.amazonaws.com, used via the
#                     AWS_BEARER_TOKEN_BEDROCK env var.
#   --access-key      a regular IAM access key pair, used via
#                     AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY (SigV4).
#
# Either way the user can only invoke models — a leaked credential can't
# touch IAM, S3 or anything else in the account. Never run this for, or
# issue access keys to, the root user.
#
# Usage:
#   ./create-bedrock-key.sh [--access-key] <iam-username> [credential-age-days]
#
#   --access-key          issue an access key pair instead of a bearer key
#   <iam-username>        identity to issue the key for (created if missing)
#   [credential-age-days] bearer keys only: optional expiry in days; omit for
#                         a non-expiring key. Access keys never expire —
#                         rotate them yourself.
#
# Examples:
#   ./create-bedrock-key.sh alice                 # long-term bearer key for alice
#   ./create-bedrock-key.sh bob 90                # bearer key that expires in 90 days
#   ./create-bedrock-key.sh --access-key carol    # access key pair for carol

set -euo pipefail

USAGE="Usage: $0 [--access-key] <iam-username> [credential-age-days]"
MODE=bearer
if [ "${1:-}" = "--access-key" ]; then
  MODE=access-key
  shift
fi
USER_NAME="${1:?$USAGE}"
AGE_DAYS="${2:-}"
if [ "$MODE" = access-key ] && [ -n "$AGE_DAYS" ]; then
  echo "error: access keys don't support an expiry; rotate them instead" >&2
  exit 1
fi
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
#    CallWithBearerToken is kept in both modes: it's needed for bearer keys,
#    and lets an access-key user mint short-term bearer tokens too.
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

# 3a. Access key mode: issue an access key pair and stop.
if [ "$MODE" = access-key ]; then
  # IAM allows at most two access keys per user.
  COUNT=$(aws iam list-access-keys --user-name "$USER_NAME" \
    --query 'length(AccessKeyMetadata)' --output text)
  if [ "$COUNT" -ge 2 ]; then
    echo "error: $USER_NAME already has 2 access keys; delete one first:" >&2
    echo "  aws iam list-access-keys --user-name $USER_NAME" >&2
    exit 1
  fi

  RESP=$(aws iam create-access-key --user-name "$USER_NAME")
  AK_ID=$(echo "$RESP"     | jq -r '.AccessKey.AccessKeyId')
  AK_SECRET=$(echo "$RESP" | jq -r '.AccessKey.SecretAccessKey')

  cat <<EOF

============= Bedrock access key issued =============
 identity   : $USER_NAME
 key id     : $AK_ID
 secret     : $AK_SECRET
=====================================================

The secret is shown only once. Share it securely. The recipient can use:

  export AWS_ACCESS_KEY_ID="$AK_ID"
  export AWS_SECRET_ACCESS_KEY="$AK_SECRET"

or, better, keep it out of shell history and .env files with a profile:

  aws configure --profile bedrock     # paste the key id + secret
  export AWS_PROFILE=bedrock

Access keys don't expire. Rotate by issuing a second key, switching over,
then revoking the old one:
  aws iam delete-access-key --user-name $USER_NAME --access-key-id $AK_ID
EOF
  exit 0
fi

# 3b. Bearer mode: issue the Bedrock API key.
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
