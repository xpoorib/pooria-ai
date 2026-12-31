# AI integration architecture audit

Audit date: 2026-12-20. Scope: this repository's committed POORIA AI sources and the POORIA compiler/runtime contract used to compile and run them. No provider credentials were available; no real inference was claimed.

## Implemented architecture

`src/AI.pooria` is an application-level library built on POORIA's standard modules. It does not register new runtime natives or link an inference engine. `configure` presets and `custom`/`custom_env` create a common config map; `chat` / `chat_with_tools` and `embeddings` make synchronous JSON HTTP calls against an OpenAI-compatible base URL. `chat_request` and `embeddings_request` normalize successful responses and map expected failures into categories and status values. `chat_retry` and `embeddings` apply a bounded policy to those results.

Current presets:

| Name | Base endpoint | Key source | Implemented interface |
|---|---|---|---|
| `openai` | `https://api.openai.com/v1` | `OPENAI_API_KEY` | Compatible chat + embedding JSON routes |
| `groq` | `https://api.groq.com/openai/v1` | `GROQ_API_KEY` | Compatible chat + embedding JSON routes, subject to model/API support |
| `openrouter` | `https://openrouter.ai/api/v1` | `OPENROUTER_API_KEY` | Compatible routes; adds `HTTP-Referer` and `X-Title` |
| `ollama` | `http://127.0.0.1:11434/v1` | none | Existing server's compatible routes only |
| custom | application URL | literal key or `custom_env` variable name | Generic OpenAI-compatible request contract |

Endpoint/model capabilities can differ: these presets are routing/configuration, not proof that every model supports embeddings, tool calling, or every compatibility detail. Consult the endpoint owner's documentation and configure an explicit compatible model.

## Validation and reliability added

- Config constructor checks for model/base URL, timeout 0..600000 ms, retry count 0..5, HTTPS remote custom endpoints, loopback-only HTTP, and disallowed URL userinfo/query/fragment characters. This is intentionally not an SSRF/security-grade URL parser.
- Hosted preset credentials are referenced by environment-variable name in config and read at request time. `custom_env` does the same for caller-chosen names. A literal `custom` key remains in its config map; prefer `custom_env` where possible. Missing hosted credentials fail before HTTP.
- Chat input requires 1..1000 `{role, content}` entries, known compatible roles, text content, and bounded serialized size. Tool definitions are bounded and checked for function type, names, and JSON serializability before dispatching an HTTP request.
- Embedding input is limited to 1..2048 non-empty texts, at most 100,000 code points each and 2,000,000 total. Returned count must match. Embedding items must have numeric, non-empty, equal-dimension vectors; if indexes are provided they must match response order.
- Chat responses require a JSON object with non-empty `choices`, a valid first `message`, text/null content, object usage if present, and syntactically valid object arguments for returned function tool calls. Embedding response shape is separately validated. Failure categories include `configuration`, `validation`, `transport`, `http`, `malformed_response`, `invalid_structured_output`, and `invalid_output`.
- Chat and embedding retry policies are bounded to 0..5 additional attempts for transport errors, 429 and 5xx. Backoff is 100 ms per retry ordinal; integer 429 `Retry-After` is used up to 30 s. HTTP-date Retry-After is not parsed. 4xx except 429 are not retried. There is no shared proactive token/request rate limiter, and each retry gets its own HTTP timeout.
- Returned HTTP response bodies and model JSON are scrubbed for the exact API key text before parsing/returning. This catches direct echoes, not encoded/obfuscated values. No logging is performed by the AI library; consumers must avoid printing config, prompts, raw responses, error bodies or tool arguments.

## Upstream runtime boundary

The module relies on POORIA's existing synchronous `HTTP.http_request` and `JSON` module. HTTP(S) currently requires `curl`, follows redirects, buffers response bodies (upstream default ceiling 64 MiB), and has whole-second timeout granularity. The AI timeout is per attempt and rounds up in the transport. HTTP response headers are available to the library for `Retry-After` parsing. Cancellation, nonblocking requests, and a streaming response reader are absent from this transport contract, so this repository does not implement them.

The runtime passes curl request headers using process argv. Environment-referenced keys reduce their lifetime in a POORIA config map, but do **not** prevent local process-inspection of the spawned curl arguments. This is upstream transport behavior and cannot be corrected safely from this library alone. `SECURITY.md` documents the consequence and operational guidance.

## Native local inference investigation

**llama.cpp:** There are no source bindings, C headers, linked libraries, model-loading routines, build flags, or llama.cpp tests in this repository. The only possible route in this version is caller-configured HTTP to an independently operated service if it happens to implement the OpenAI-compatible endpoints. Ollama is a preset targeting an external Ollama server, not a llama.cpp integration. We make no direct llama.cpp or generic llama server compatibility claim.

**ONNX Runtime:** There are no ONNX Runtime headers, libraries, C API code, model/session handling, build flags, adapters, or tests in this repository. No ONNX Runtime integration is implemented.

POORIA source modules can declare native names for runtime registration, but this library did not need a native binding for JSON HTTP. The presence of native declarations in POORIA does not imply an AI native/plugin API or a functioning llama.cpp/ONNX adapter. Implementing either direct engine integration would require explicit ownership/build/runtime integration work and independent memory-safety/model tests; it is not represented by stubs here.

## Streaming and cancellation feasibility

Streaming is not already implemented. The current HTTP client only returns a fully buffered response map; SSE parsing after completion would not provide streaming. Cancellation is likewise not possible while a synchronous native blocks. `stream:false` is set explicitly to avoid requesting unsupported output. To add real streaming/cancellation, the runtime transport must expose a callback/iterator or readable stream and a cancellation handle, define lifecycle/error semantics, and pass those across the POORIA API without retaining unsafe VM values. That work belongs at the runtime boundary before a reliable POORIA wrapper can be written.

## Verification

`tests/provider_contract.py` starts a loopback-only test double with deterministic canned responses. It validates request headers/body, malformed bodies/shapes, bad tool and embedding payloads, 401-safe config/key behavior, HTTP errors, retry counts and Retry-After delay paths, timeout mapping, missing-key validation, response/error redaction, prompt/classification/retrieval helpers. These fixture replies are not model inference. CI builds the relevant POORIA compiler and executes this test; no paid provider is required. No live provider test has been run.
