# Provider guide

The implementation targets OpenAI-compatible REST endpoints. It makes ordinary JSON requests; it does not use provider SDKs, proprietary streaming protocols, or fabricate fallback output.

## OpenAI, Groq and OpenRouter

Set the provider's environment variable in the process environment, then call `AI.configure(provider, model)`. Base URL defaults:

- OpenAI: `https://api.openai.com/v1`, `OPENAI_API_KEY`
- Groq: `https://api.groq.com/openai/v1`, `GROQ_API_KEY`
- OpenRouter: `https://openrouter.ai/api/v1`, `OPENROUTER_API_KEY`

OpenRouter requests include `HTTP-Referer` and `X-Title` metadata. Provider/model availability, token pricing, retention, content policy and model-specific request parameters are controlled by those vendors; consult their current documentation. POORIA AI does not decide whether the service is paid or free.

Only ordinary `messages`, `model`, `stream:false`, and optional compatible `tools` / `tool_choice` are submitted. Sampling controls, max-token options, vendor-specific JSON-schema modes, and image/audio payloads are not currently exposed.

## Ollama

Run Ollama separately and pull/select a model yourself. `AI.configure("ollama", model)` targets `http://127.0.0.1:11434/v1`. The server must expose OpenAI-compatible chat and/or embeddings routes for the requested operation. `AI.custom` can select a different local address (for example a llama.cpp server that implements this HTTP contract), but no direct llama.cpp binding or compatibility guarantee is provided.

Local model inference is useful for development without paid hosted APIs. Ensure the endpoint is genuinely local/trusted: a loopback URL can be changed by configuration, proxies, DNS or application deployment. No model weights or daemon are bundled.

## Compatible gateways and test servers

Use `AI.custom(provider, model, base_url, api_key, timeout_ms, retries)` for compatible endpoints, or `AI.custom_env(provider, model, base_url, secret_env, timeout_ms, retries)` to avoid putting a literal secret in the config map. The endpoint must handle `/chat/completions` and/or `/embeddings`, and return the expected JSON structures. `provider` is metadata (except OpenRouter's two headers), while `base_url` controls routing. Remote custom URLs require HTTPS; local plaintext HTTP is limited to loopback host spellings. This does not defend against DNS rebinding, proxies, custom transports or other SSRF paths. Configure endpoints only from trusted settings. Timeout range is 0..600000 ms and retries 0..5; each retry receives a fresh timeout.

The provider contract test in `tests/provider_contract.py` runs a test-only local HTTP server with fixed canned responses. It checks protocol and error handling only. It does not verify model quality, vendor uptime, a live credential, or real inference. There are no recorded live requests in this release.
