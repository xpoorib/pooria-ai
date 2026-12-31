# Roadmap

This roadmap distinguishes shipped code from planned work. No future item should be described as supported until implemented and tested against the real POORIA toolchain.

## 0.1 — current

- [x] POORIA OpenAI-compatible chat and embeddings calls over upstream HTTP/JSON.
- [x] Presets for OpenAI, Groq, OpenRouter and an Ollama-compatible local server.
- [x] Provider-independent failures, malformed response checks, bounded chat retry, usage passthrough.
- [x] JSON syntax/top-level type checks, tool-call proposals without execution, exact-label classification.
- [x] Local text file chunking, cosine similarity, exact in-memory retrieval, RAG chat assembly.
- [x] Local contract test double, POORIA examples, API/security/provider docs.

## Next, subject to runtime capabilities

1. **Runtime transport hardening** — upstream HTTP should stop exposing headers in process argv, support precise timeouts, cancellation, response streaming, bounded retries and configurable response limits. This library currently cannot implement those guarantees itself.
2. **Verified live provider matrix** — execute non-sensitive real smoke tests only with explicitly supplied credentials and approved network access; capture no prompts/secrets in logs.
3. **Structured data** — optional provider JSON mode plus caller-supplied schema validation after safe implementation and tests.
4. **Embedding/RAG resilience** — embedding retries and returned count/dimension/order checks are implemented; remaining work includes chunk overlap/token-aware splitting and optional persistent/indexed vector stores with performance tests.
5. **Agent orchestration** — only after a POORIA permission/approval abstraction can be exercised end-to-end. Any dispatcher must make authorization and argument validation explicit; no default shell/filesystem execution.
6. **Media and local engines** — assess image/speech APIs and llama.cpp/ONNX Runtime integrations only if an explicit native extension or runtime interface is supported upstream. Do not duplicate model runtimes.

## Explicit non-goals for this release

- Claiming streaming, asynchronous execution, cancellation, direct C FFI/native inference, full JSON Schema validation, model training, production-certified security, or live vendor verification.
- Automatically uploading documents, executing tool calls, or inventing completion results.
