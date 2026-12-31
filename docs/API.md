# API reference

Import the module with `use "../src/AI.pooria".` from repository examples. Its exported names are accessed through `AI.*`. It imports only POORIA standard-library modules. Public values are POORIA maps/lists; result maps contain `ok` (`Bool`) and, on failure, `category`, `message`, and `status`.

## Configuration and chat

```pooria
AI.configure(provider as Text, model as Text) as Map[Any, Any]
AI.custom(provider as Text, model as Text, base_url as Text,
          api_key as Text, timeout_ms as Int, retries as Int) as Map[Any, Any]
AI.custom_env(provider as Text, model as Text, base_url as Text,
              secret_env as Text, timeout_ms as Int, retries as Int) as Map[Any, Any]
AI.message(role as Text, content as Text) as Map[Any, Any]
AI.chat(config as Map[Any, Any], messages as List[Any]) as Map[Any, Any]
AI.chat_with_tools(config as Map[Any, Any], messages as List[Any],
                   tools as List[Any]) as Map[Any, Any]
```

`configure` supports `openai`, `groq`, `openrouter`, and `ollama`. It stores the hosted provider's environment-variable name in the configuration and reads the secret only when making a request; the returned map does not contain the hosted key value. It returns `{ok:false, category:"configuration", ...}` for an unknown provider. `custom` permits an OpenAI-compatible endpoint and stores its literal key in the config; prefer `custom_env(provider, model, base_url, secret_env, timeout_ms, retries)` to reference a named environment variable instead. Remote custom endpoints must use HTTPS; plain HTTP is allowed only for loopback hosts. Timeout values are 0..600000 ms; retries are 0..5. Endpoints reject query, fragment and userinfo characters. This is basic validation, not complete SSRF protection; keep endpoint configuration under trusted application control.

Chat requests are JSON POSTs to `<base_url>/chat/completions`, with `stream:false`. Messages must be 1..1000 objects with role in `system`, `developer`, `user`, `assistant`, `tool`, text `content`, no more than 1,000,000 characters per message and 2,000,000 serialized characters total. Tools are limited to 128 JSON-compatible function declarations, each named and bounded; the aggregate serialized request ceiling is 2,000,000 characters. Embedding inputs must be 1..2048 non-empty text strings, at most 100,000 characters each and 2,000,000 total. These are early request guards, not provider token-limit calculations. The success map includes:

```text
{
  ok: true,
  category: "",
  message: "",
  status: 200,
  content: <Text, or "" when content is null for a tool-call response>,
  assistant_message: <provider message map>,
  tool_calls: <provider tool_calls array or []>,
  usage: <provider usage map or {}>,
  raw: <provider response object>
}
```

Failure categories include `configuration`, `validation`, `transport`, `http`, `malformed_response`, `invalid_structured_output`, `invalid_output`, and `document`. HTTP failures preserve the HTTP status and response body. Transport failures have status 0 and a runtime-derived message. Avoid logging full `raw` responses or error bodies if prompts may contain private data.

Chat and embedding retries are bounded to 0–5 and apply to transport failures, HTTP 429 and HTTP 5xx. Backoff is linear at 100 ms per retry ordinal. An integer `Retry-After` header is honored for 429 and capped at 30 seconds; HTTP-date syntax is not supported. 4xx errors other than 429 are not retried. Each retry starts a new per-attempt timeout, so total elapsed time can exceed `timeout_ms`. Calls are synchronous. There is no proactive shared rate limiter.

## Structured data, prompts and tools

```pooria
AI.structured(config, messages, expected_type) as Map[Any, Any]
AI.prompt(template_text, values as Map[Any, Any]) as Text
AI.tool_authorized(approved_names as List[Any], proposed_name as Text) as Bool
```

`structured` parses completion content with POORIA's depth-limited JSON parser and can require `object`, `array`, `string`, `number`, `boolean`, `null`, or `any`. It does **not** enforce a schema, required fields, or value ranges. `prompt` replaces literal `{key}` markers using `to_text`; this is substitution, not a safe templating language. Treat all substituted/model-provided content as untrusted.

`chat_with_tools` forwards tool definitions using the OpenAI-compatible format and returns `tool_calls` unchanged. `tool_authorized` performs an exact name allowlist membership check only. Neither function executes tools. Your application must obtain explicit authorization for consequential actions, validate IDs/arguments against an application-owned schema, enforce per-user permissions, and safely dispatch.

## Embeddings, vectors and retrieval

```pooria
AI.embeddings(config, inputs as List[Any]) as Map[Any, Any]
AI.cosine_similarity(left as List[Any], right as List[Any]) as Num
AI.ingest_file(path as Text, chunk_chars as Int) as Map[Any, Any]
AI.retrieve(query_vector as List[Any], documents as List[Any],
            vectors as List[Any], limit as Int) as List[Any]
AI.rag_prompt(question as Text, retrieved as List[Any]) as Text
AI.rag(config, question as Text, documents as List[Any], vectors as List[Any],
       query_vector as List[Any], limit as Int) as Map[Any, Any]
```

Embeddings POST to `<base_url>/embeddings` with the configured model. The response includes `embeddings` (list of numeric vectors) and provider `usage` when present. Input/output counts must match; each vector must be non-empty, numeric and match the other vectors' dimensions. If a response item includes an `index`, it must match its returned position. The application chooses the embedding model and calls this API explicitly.

`cosine_similarity` returns `-2.0` for empty, dimension-mismatched, or zero-norm vectors; non-numeric members raise a catchable conversion fault. Otherwise the mathematical range is `[-1, 1]`. `retrieve` returns up to `limit` maps `{text, score, index}` sorted by descending similarity and skips invalid-shape scores. It expects caller-aligned texts and vectors. The exact scan/sort is not optimized for large corpora.

`ingest_file` reads only a local file via `Files.read`, then returns `{ok:true, source, chunks}`. It does not upload, embed, or retain a private document. Chunk size is code points (not bytes or model tokens); it has no overlap or PDF/Office parsing. `rag` takes a caller-supplied query vector and performs retrieval before sending question/context to chat. For providers with separate chat and embedding models, call `embeddings` using a separate embedding config, then call `rag` with the chat config. Context is explicitly framed as untrusted data.

## Classification

```pooria
AI.classify(config, text as Text, labels as List[Any]) as Map[Any, Any]
```

This sends text to the configured model with an instruction to pick a label, then accepts only an exact match in `labels`. This is a prompt-based classifier, not a deterministic ML model. The text leaves the machine only when the caller invokes this function with a configured remote provider; use Ollama or another approved endpoint for local-only processing.

## Timeouts and cancellation

`timeout_ms` is passed to the upstream `HTTP.http_request`. That implementation rounds positive HTTP timeouts up to whole seconds, uses 30 seconds when 0, and caps response bodies at its current default 64 MiB. It requires system `curl` for HTTP(S), follows redirects, and is synchronous. POORIA has no request cancellation mechanism; cancelling a task or interrupting a blocked request is not exposed here.
