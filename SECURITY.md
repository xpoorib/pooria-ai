# Security policy and threat notes

POORIA AI is pre-1.0 and is not a security-certified agent framework. Report suspected vulnerabilities privately to the repository maintainers rather than filing public exploit details.

## Credentials and transport

- Never commit API keys. `AI.configure` and `AI.custom_env` keep environment variable names (not secret values) in the returned config and fetch the current environment value for each request. `AI.custom` accepts and retains a literal key in the returned config; prefer `custom_env` where practical. Examples and provider tests use only fake test credentials.
- Do not print or persist the config map (it contains `api_key`), raw provider response, prompt contents, tool arguments, or provider error body without review.
- **Transport limitation:** the POORIA HTTP client passes request headers to the system `curl` process using argv arguments. Authorization can consequently be visible to local process-inspection tools depending on OS permissions even though POORIA config avoids retaining environment-based secrets. This repository does not control that runtime transport. Do not use it for sensitive credentials on shared/untrusted hosts until the runtime provides a protected header channel.
- Chat content and provider HTTP error bodies are scrubbed for the exact API key string before JSON parsing or returning. This is defense-in-depth, not a general DLP boundary: encoded, transformed, split or otherwise obfuscated secrets are not guaranteed to be detected. Keep providers from receiving secrets in prompts in the first place.
- Require HTTPS for remote endpoints. The client follows redirects; do not assume a custom endpoint or redirect target is trusted. `AI.custom` is intentionally configurable, so do not allow untrusted users to choose base URLs (SSRF risk).
- Use process-level secret injection from a secret manager where possible, restrict process/host access, rotate credentials, and use least-privilege provider keys. Environment variables reduce accidental source disclosure but are not a complete secret boundary.

## Documents, model output and tools

- `ingest_file` reads local text only. It does not upload by itself. Calling `embeddings`, `chat`, `classify`, or `rag` with a remote provider transmits the data supplied by the caller. The application must explicitly select that provider and endpoint and obtain any needed user consent before sending private documents.
- Model responses, tool names, tool arguments, generated JSON, classification labels, and retrieved content are untrusted. Top-level JSON validation and exact classification labels do not establish semantic safety.
- `chat_with_tools` never executes tools. The application dispatcher must authenticate the requester, validate the tool name and every argument, apply least-privilege permissions, require explicit user/application authorization for consequential operations, and log/audit safely. Do not treat `tool_authorized` as a complete policy engine.
- RAG context is framed as untrusted text; this is prompt guidance, not an enforcement boundary. Do not place credentials or secrets in retrieval corpora or assume prompt injection is prevented.

## Runtime and resource limits

The current upstream HTTP client is synchronous, buffers responses, uses whole-second timeout granularity for HTTP(S), and applies a runtime response-size ceiling. There is no cancellation API or streaming. Retry count is bounded for chat and embedding requests but can repeat a request after a transient response; use suitable application behavior. Integer 429 `Retry-After` delays are honored up to 30 seconds, while HTTP-date values are ignored. Large in-memory vector inputs can consume substantial memory and CPU.

The Python HTTP server in `tests/provider_contract.py` is a test double with canned deterministic responses. It is only used by tests and must not be represented as a production inference provider.
