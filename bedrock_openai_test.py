# /// script
# requires-python = ">=3.9"
# dependencies = ["openai>=1.0"]
# ///
"""Quick LLM test against Amazon Bedrock's OpenAI-compatible endpoint,
authenticating with AWS_BEARER_TOKEN_BEDROCK as the API key."""
import os
import sys
from openai import OpenAI

REGION = os.environ.get("AWS_REGION", "us-east-1")
token = os.environ.get("AWS_BEARER_TOKEN_BEDROCK")
if not token:
    sys.exit("AWS_BEARER_TOKEN_BEDROCK is not set in the environment")

client = OpenAI(
    base_url=f"https://bedrock-runtime.{REGION}.amazonaws.com/openai/v1",
    api_key=token,
)

resp = client.chat.completions.create(
    model="openai.gpt-oss-20b-1:0",
    messages=[{"role": "user", "content": "Reply with exactly: Bedrock OpenAI-client test OK"}],
    max_tokens=64,
    temperature=0,
)

print("reply:", resp.choices[0].message.content.strip())
print("usage:", resp.usage)
