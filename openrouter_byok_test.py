# /// script
# requires-python = ">=3.9"
# dependencies = ["openai>=1.0"]
# ///
"""Quick LLM test against Bedrock via OpenRouter BYOK.

OpenRouter exposes an OpenAI-compatible API. With BYOK, the Bedrock API key
is configured in the OpenRouter workspace settings (not per-request):
  https://openrouter.ai/workspaces/default/byok

Once configured, OpenRouter automatically routes requests through your
AWS account — no extra headers needed.

Set OPENROUTER_API_KEY to your OpenRouter key.
"""
import os
import sys
from openai import OpenAI

or_key = os.environ.get("OPENROUTER_API_KEY")
if not or_key:
    sys.exit("OPENROUTER_API_KEY is not set in the environment")

client = OpenAI(
    base_url="https://openrouter.ai/api/v1",
    api_key=or_key,
)

resp = client.chat.completions.create(
    model="anthropic/claude-sonnet-4",
    messages=[{"role": "user", "content": "Reply with exactly: OpenRouter BYOK Bedrock test OK"}],
    max_tokens=64,
    temperature=0,
    extra_body={
        "provider": {
            "order": ["amazon-bedrock"],
            "allow_fallbacks": False,
        }
    },
)

print("reply:", resp.choices[0].message.content.strip())
print("usage:", resp.usage)
