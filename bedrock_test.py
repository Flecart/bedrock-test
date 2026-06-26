# /// script
# requires-python = ">=3.9"
# dependencies = ["boto3>=1.39", "botocore[crt]>=1.39", "awscrt"]
# ///
"""Quick LLM test against Amazon Bedrock using AWS_BEARER_TOKEN_BEDROCK."""
import os
import sys
import boto3

REGION = os.environ.get("AWS_REGION", "us-east-1")

if not os.environ.get("AWS_BEARER_TOKEN_BEDROCK"):
    sys.exit("AWS_BEARER_TOKEN_BEDROCK is not set in the environment")

# Candidate model IDs to try (first that works wins). Bedrock uses provider-
# prefixed IDs; cross-region inference profiles carry a us. prefix.
CANDIDATES = [
    "us.anthropic.claude-opus-4-8",
    "us.anthropic.claude-sonnet-4-6",
    "us.anthropic.claude-haiku-4-5-20251001-v1:0",
]

rt = boto3.client("bedrock-runtime", region_name=REGION)

prompt = "Reply with exactly: Bedrock bearer-token test OK"

for model_id in CANDIDATES:
    try:
        resp = rt.converse(
            modelId=model_id,
            messages=[{"role": "user", "content": [{"text": prompt}]}],
            inferenceConfig={"maxTokens": 64, "temperature": 0},
        )
        text = resp["output"]["message"]["content"][0]["text"]
        usage = resp.get("usage", {})
        print(f"OK  model={model_id}  region={REGION}")
        print(f"reply: {text.strip()}")
        print(f"usage: {usage}")
        break
    except Exception as e:
        print(f"skip {model_id}: {type(e).__name__}: {e}")
else:
    sys.exit("No candidate model succeeded — check region / model access.")
