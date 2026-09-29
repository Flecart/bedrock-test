# /// script
# requires-python = ">=3.9"
# dependencies = ["boto3>=1.39"]
# ///
"""Quick LLM test against Amazon Bedrock using regular IAM credentials
(AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY, or AWS_PROFILE) signed with SigV4.

Issue credentials with:  scripts/create-bedrock-key.sh --access-key <iam-user>
"""
import os
import sys
import boto3
from botocore.exceptions import ClientError, NoCredentialsError

REGION = os.environ.get("AWS_REGION", "us-east-1")

# botocore prefers a bearer token when one is set, so drop it to make sure
# this test really exercises the access-key (SigV4) path.
if os.environ.pop("AWS_BEARER_TOKEN_BEDROCK", None):
    print("note: ignoring AWS_BEARER_TOKEN_BEDROCK for this test")

# Standard credential chain: env vars, then AWS_PROFILE / ~/.aws/credentials.
session = boto3.Session(region_name=REGION)
if session.get_credentials() is None:
    sys.exit("No AWS credentials found — set AWS_ACCESS_KEY_ID and "
             "AWS_SECRET_ACCESS_KEY, or AWS_PROFILE")

# Show which identity we're calling as. GetCallerIdentity needs no IAM
# permission, so it works even with the invoke-only policy.
try:
    arn = session.client("sts").get_caller_identity()["Arn"]
except (NoCredentialsError, ClientError) as e:
    sys.exit(f"Credentials rejected: {e}")
print(f"identity: {arn}")
if arn.endswith(":root"):
    print("WARNING: these are root-user keys — use a scoped IAM user instead")

MODEL_ID = "us.anthropic.claude-sonnet-4-6"

rt = session.client("bedrock-runtime")
resp = rt.converse(
    modelId=MODEL_ID,
    messages=[{"role": "user", "content": [{"text": "Reply with exactly: Bedrock access-key test OK"}]}],
    inferenceConfig={"maxTokens": 64, "temperature": 0},
)

print(f"OK  model={MODEL_ID}  region={REGION}")
print("reply:", resp["output"]["message"]["content"][0]["text"].strip())
print("usage:", resp.get("usage", {}))
