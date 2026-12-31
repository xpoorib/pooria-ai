# Changelog

## 0.1.0 — unreleased

- Add POORIA AI module for OpenAI-compatible chat and embedding requests, with presets for OpenAI, Groq, OpenRouter and Ollama.
- Add provider-independent result categories, response-shape checks, bounded chat retries, JSON output parsing/type checks, prompt substitution and exact-label classification.
- Add tool-call proposal passthrough without execution, cosine similarity, vector ranking, local text chunking and retrieval-augmented chat assembly.
- Add local HTTP test-double contract suite and POORIA examples/docs.
- Add request/input bounds, stricter chat/tool/embedding response validation, hosted-key environment references, custom environment-backed keys, API-key echo scrubbing, local/HTTPS endpoint checks, and bounded `Retry-After`-aware retries for chat and embeddings.
- No live provider integration was verified. Streaming, cancellation, direct native local inference and full JSON Schema validation remain unavailable.
