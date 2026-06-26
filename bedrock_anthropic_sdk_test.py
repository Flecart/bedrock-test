# /// script
# requires-python = ">=3.9"
# dependencies = ["anthropic[bedrock]>=0.69"]
# ///
"""Quick LLM test against Amazon Bedrock using the Anthropic SDK's Bedrock
client, authenticating with AWS_BEARER_TOKEN_BEDROCK.

NOTE: The bearer token authenticates fine here (no 401/403). On accounts that
haven't submitted Anthropic's "use case details" form, the InvokeModel path used
by AnthropicBedrock returns a 404 asking you to fill out that form first. Once
submitted, this script works against the same Claude models as the boto3 path.
"""
import os
import sys
from anthropic import AnthropicBedrock

REGION = os.environ.get("AWS_REGION", "us-east-1")
if not os.environ.get("AWS_BEARER_TOKEN_BEDROCK"):
    sys.exit("AWS_BEARER_TOKEN_BEDROCK is not set in the environment")

client = AnthropicBedrock(aws_region=REGION)

resp = client.messages.create(
    model="us.anthropic.claude-sonnet-4-6",
    max_tokens=64,
    messages=[{"role": "user", "content": "Reply with exactly: Bedrock Anthropic-SDK test OK"}],
)

print("reply:", resp.content[0].text.strip())
print("usage:", resp.usage)
