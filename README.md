# bedrock-test

Quick experiments calling LLMs on **Amazon Bedrock** using a Bedrock **API key**
(the `AWS_BEARER_TOKEN_BEDROCK` bearer token) — no AWS access keys or SigV4 setup.

Each script is a self-contained [uv](https://docs.astral.sh/uv/) script with
inline dependencies (PEP 723), so there's nothing to install.

## Setup

```bash
cp .env.example .env
# paste your Bedrock API key into .env (AWS_BEARER_TOKEN_BEDROCK)
```

Generate a Bedrock API key in the AWS console under **Bedrock → API keys**.
`.env` is gitignored — keep your token out of version control.

## Running

Each script loads the token from `.env`:

```bash
set -a && . ./.env && set +a
uv run bedrock_test.py                 # Claude via boto3 Converse
uv run bedrock_openai_test.py          # gpt-oss via the OpenAI client
uv run bedrock_anthropic_sdk_test.py   # Claude via the Anthropic Bedrock SDK
uv run bedrock_access_key_test.py      # Claude via boto3, IAM access keys (SigV4)
```

### Using IAM access keys instead of a bearer token

`bedrock_access_key_test.py` authenticates with ordinary AWS credentials
instead of the bearer token. Issue a scoped, invoke-only key pair with:

```bash
scripts/create-bedrock-key.sh --access-key <iam-user>
```

Then export `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY`, or preferably store
them in a profile (`aws configure --profile bedrock`) and set
`AWS_PROFILE=bedrock`. Never use root-user access keys. Access keys don't
expire, so rotate them: IAM allows two per user, so you can switch over
before deleting the old one. `list-bedrock-keys.sh` and `revoke-bedrock-key.sh`
take the same `--access-key` flag.

## The three approaches

| Script | Client | Models it reaches | Status on this account |
|---|---|---|---|
| `bedrock_test.py` | `boto3` `bedrock-runtime` Converse | Claude, Nova, all Bedrock text models | ✅ works (Claude Sonnet 4.6) |
| `bedrock_openai_test.py` | `openai` SDK → `/openai/v1` | **only** `openai.gpt-oss-*` | ✅ works (gpt-oss-20b) |
| `bedrock_anthropic_sdk_test.py` | `anthropic` `AnthropicBedrock` | Claude | ⚠️ auth OK, see note below |

### Key findings

- **The bearer token works as auth for all three clients.** For the OpenAI and
  Anthropic SDKs you pass it (or let it be read from the env) instead of an AWS
  credential — no SigV4 needed. For boto3 it's read automatically, but the
  credential resolver needs the `botocore[crt]` extra installed.

- **The OpenAI-compatible endpoint only serves the `openai.gpt-oss-*` models.**
  Pointing the OpenAI client at any Claude model ID returns
  `404 "doesn't support this API"` — Anthropic models are not exposed there.

- **Claude models require a `us.`-prefixed inference-profile ID** on the Converse
  path (e.g. `us.anthropic.claude-sonnet-4-6`), not the bare on-demand ID.

- **`AnthropicBedrock` authenticates with the bearer token**, but accounts that
  haven't submitted Anthropic's *use case details* form get a 404 on the
  InvokeModel path asking them to fill it out first. After that it reaches the
  same Claude models as boto3.

- `anthropic.claude-opus-4-8` is listed for the region but **not granted** to
  this account (AccessDenied); Sonnet 4.6 and Haiku 4.5 are available.

## Choosing a client

- Want **Claude** today → `boto3` Converse (`bedrock_test.py`).
- Want a **gpt-oss** model with an OpenAI-shaped API → `openai` client.
- Want the **Anthropic-native** `messages` interface for Claude → the Anthropic
  Bedrock SDK, once the use-case form is submitted.

## Configuration

| Variable | Required | Default | Notes |
|---|---|---|---|
| `AWS_BEARER_TOKEN_BEDROCK` | yes* | — | Bedrock API key (bearer token) |
| `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` | for `bedrock_access_key_test.py` | — | Or set `AWS_PROFILE` instead |
| `AWS_REGION` | no | `us-east-1` | Region the scripts target |

\* Not used by `bedrock_access_key_test.py`, which ignores it if set.
