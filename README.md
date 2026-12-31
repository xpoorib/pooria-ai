# POORIA AI

POORIA AI is a small, usable AI integration library written in POORIA. It uses the real POORIA `HTTP`, `JSON`, `Files`, `Collections`, `Strings`, and `Time` standard modules; there are no fabricated model results, required paid services, or native inference-engine dependencies.

> **Status:** early, pre-1.0. Chat, embeddings, structured JSON parsing, tool-call proposal, local text ingestion, cosine similarity and a retrieval helper are implemented. Streaming, cancellation and direct llama.cpp/ONNX Runtime bindings are not implemented. See [Limitations](#verified-capabilities-and-limitations).

## Build and test

This repository contains POORIA library source; the compiler/runtime lives in [xpoorib/pooria-language](https://github.com/xpoorib/pooria-language). Build that toolchain, then run:

```sh
make -C /path/to/pooria-language
make check POR=/path/to/pooria-language/por
make test POR=/path/to/pooria-language/por
```

`make test` runs a POORIA program against a local, explicitly fake HTTP provider in `tests/provider_contract.py`. It does not contact an AI vendor and does not present fixture output as inference. The upstream `make test` suite was also run during implementation; see the test evidence below.

## Quick start

Import from a checkout (the example path is relative to `examples/`):

```pooria
use "../src/AI.pooria".
use Files.
use Conversion.

let client be AI.configure("openai", Files.env_or("POORIA_AI_MODEL", "gpt-4o-mini")).
if not Conversion.expect_bool(client["ok"]) then
  print("Provider configuration failed: " + Conversion.expect_text(client["message"])).
else
  let history as List[Any] be [
    AI.message("system", "You are a concise assistant."),
    AI.message("user", "Explain POORIA in one sentence.")
  ].
  let answer be AI.chat(client, history).
  if Conversion.expect_bool(answer["ok"]) then
    print(answer["content"]).
  else
    print("AI request failed (" + Conversion.expect_text(answer["category"]) + ")").
  end
end
```

Set `OPENAI_API_KEY` outside source control, then execute with the upstream compiler:

```sh
export OPENAI_API_KEY='…'
/path/to/pooria-language/por run examples/chat.pooria
```

The key is never written into this repository by the library. **Important:** the current upstream HTTP implementation invokes the system `curl`; its argv-based header passing can expose an authorization header to local process-inspection tools. Use a trusted host and account, avoid shared multi-user machines, and see [SECURITY.md](SECURITY.md). This is a limitation of the current runtime transport, not a claim of fully hardened secret handling.

## Provider setup

`AI.configure(provider, model)` returns a configuration map with an environment-variable reference (not the hosted key value). It reads the key when a request is sent. `AI.custom_env(...)` provides the same reference-based pattern for compatible endpoints; `AI.custom(...)` retains the literal key in its returned map. See security notes before using the argv-based HTTP transport. Provider defaults:

| Provider | Endpoint | Environment variable |
|---|---|---|
| `openai` | `https://api.openai.com/v1` | `OPENAI_API_KEY` |
| `groq` | `https://api.groq.com/openai/v1` | `GROQ_API_KEY` |
| `openrouter` | `https://openrouter.ai/api/v1` | `OPENROUTER_API_KEY` |
| `ollama` | `http://127.0.0.1:11434/v1` | none (local server) |

The providers use OpenAI-compatible `/chat/completions` and `/embeddings` request formats. Vendor compatibility depends on the server/model supporting those routes and options. `AI.custom(provider, model, base_url, api_key, timeout_ms, retries)` supports compatible gateways and local endpoints. Configure endpoints only from trusted application configuration; do not accept arbitrary endpoint URLs from untrusted users.

Ollama local development requires a separately installed and running Ollama server and a model that supports the relevant endpoint. `examples/chat.pooria` accepts `POORIA_AI_PROVIDER=ollama`; `examples/local_rag.pooria` uses separate local chat and embedding models. No Ollama model download, server startup, or inference result is bundled or faked.

## POORIA API

See [docs/API.md](docs/API.md) for signatures and return shapes, [docs/providers.md](docs/providers.md) for setup and endpoint details, and [examples/](examples/) for runnable source.

Core functions:

- `configure(provider, model)` / `custom(...)` — provider-independent configuration.
- `message(role, content)`, `chat(config, messages)` — chat with conversation history.
- `structured(config, messages, expected_type)` — parse JSON and validate its top-level JSON type; application schema validation remains the caller's responsibility.
- `prompt(template, values)` — literal `{name}` replacement.
- `chat_with_tools(...)` — return model-proposed tool calls only. No tool is executed.
- `tool_authorized(approved_names, proposed_name)` — exact allowlist check for a dispatch layer controlled by the application.
- `embeddings(config, inputs)` — OpenAI-compatible embedding response parser.
- `cosine_similarity`, `retrieve`, `rag_prompt`, `rag` — vector ranking and retrieval-augmented prompt/chat support.
- `ingest_file(path, chunk_chars)` — local text reads and code-point chunking; uploading only occurs if the application explicitly passes content to a network function.
- `classify(...)` — accepts only an exact label from the supplied allowlist.

## Verified capabilities and limitations

Verified with the real upstream toolchain during implementation:

- The POORIA C11 compiler/VM and standard library build successfully. CI pins the upstream toolchain at `b52ee819d0db11346a1edef8ec707cb721896152`; the latest local upstream checkout also built at `c346c1c121d65733a61b16bea3baedefc8c06f7f`.
- `por check src/AI.pooria tests/provider_contract.pooria` succeeds (all module dependencies resolved by the real compiler).
- Provider contract integration executes `por run` against an ephemeral local HTTP test double: request construction/auth header, chat parsing, usage, malformed JSON and response shape, HTTP 429, 503 retry, timeout mapping, embedding validation, structured output, classification, tool-call preservation without dispatch, retrieval/RAG assembly, file chunking and templates.
- The upstream `make test` suite on local toolchain snapshot `c346c1c121d65733a61b16bea3baedefc8c06f7f` completed with 659 language unit checks, 152 package checks, 120 integration checks, 69 package-manager checks, 26 examples, 124 spec checks, and 8 fuzz-smoke targets. CI separately runs the suite on its pinned `b52ee819d0db11346a1edef8ec707cb721896152` toolchain. Upstream emitted a stack-overflow trace during an error-path integration while the suite returned success; this is recorded as observed, not assumed harmless.

Not available or not verified:

- No live OpenAI, Groq, OpenRouter or Ollama inference request was made. Developer network restrictions and absence of credentials precluded live-provider verification. Contract tests are test doubles only.
- POORIA HTTP is synchronous and buffers full responses. Therefore streaming and cancellation are not available through this library. Request timeouts are handled by the upstream runtime, rounded up to whole seconds for HTTP requests, with a documented default and a response-size ceiling.
- Automatic retries (0–5, configurable) apply to chat and embedding transport failures, HTTP 429 and HTTP 5xx. Integer `Retry-After` values on 429 are honored up to 30 seconds.
- Provider error bodies are returned as response text after exact API-key-string redaction; other prompt or personal data in an error body may remain. Vendor-specific error schemas are not normalized beyond category/status.
- Tool definitions and arguments are not deeply JSON-schema validated and are never dispatched. The app must authenticate/authorize each proposed action and validate arguments independently.
- Structured output checks JSON parseability and an optional top-level JSON type, not a complete JSON Schema.
- Retrieval is an in-memory exact cosine scan with an insertion sort, intended for modest data sets. Chunking counts Unicode code points, not tokens. No vector database or persistent index is included.
- Optional local inference is via an existing Ollama OpenAI-compatible HTTP server only. No llama.cpp or ONNX Runtime adapter exists; no C11 AI integration layer was needed for the current HTTP/JSON surface.
- Basic statistical/ML functionality is limited to cosine similarity, retrieval ranking and classification as a provider prompt wrapper. No model training is included.

## Security and contributing

Read [SECURITY.md](SECURITY.md) before handling private documents or credentials. Model output is untrusted. The library never ingests documents automatically; endpoint calls must be explicitly made by application code. Consequential tool calls require an application-owned authorization step. See [ROADMAP.md](ROADMAP.md) for deferred work.
