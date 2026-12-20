# Contract/integration test against a local HTTP test double. No inference
# result from this fixture is real or suitable for application use.
use "../src/AI.por".
use Files.
use Conversion.

let endpoint as Text be Files.env("AI_TEST_URL").
let cfg be AI.custom("openai-compatible", "contract-model", endpoint, "contract-test-key", 5000, 1).
if not Conversion.expect_bool(cfg["ok"]) then
  print("FAIL: " + "configuration should succeed").
end

let invalid_config be AI.chat({"ok": true}, [AI.message("user", "should not send")]).
if Conversion.expect_bool(invalid_config["ok"]) or invalid_config["category"] != "configuration" then
  print("FAIL: incomplete configuration must return a provider-independent error").
end

Files.set_env("GROQ_API_KEY", "fixture-groq-key").
let groq_preset be AI.configure("groq", "fixture-model").
if not Conversion.expect_bool(groq_preset["ok"]) or groq_preset["base_url"] != "https://api.groq.com/openai/v1" or groq_preset["api_key"] != "fixture-groq-key" then
  print("FAIL: Groq preset or environment configuration failed").
end
Files.set_env("OPENROUTER_API_KEY", "fixture-router-key").
let router_preset be AI.configure("openrouter", "fixture-model").
if not Conversion.expect_bool(router_preset["ok"]) or router_preset["base_url"] != "https://openrouter.ai/api/v1" or router_preset["api_key"] != "fixture-router-key" then
  print("FAIL: OpenRouter preset or environment configuration failed").
end
let ollama_preset be AI.configure("ollama", "local-fixture-model").
if not Conversion.expect_bool(ollama_preset["ok"]) or ollama_preset["base_url"] != "http://127.0.0.1:11434/v1" then
  print("FAIL: Ollama local preset configuration failed").
end
let router_cfg be AI.custom("openrouter", "openrouter-contract", endpoint, "contract-test-key", 5000, 0).
let router_result be AI.chat(router_cfg, [AI.message("user", "OpenRouter headers")]).
if not Conversion.expect_bool(router_result["ok"]) then
  print("FAIL: OpenRouter-compatible request metadata was not sent").
end

let result be AI.chat(cfg, [AI.message("user", "hello contract server")]).
if not Conversion.expect_bool(result["ok"]) then
  print("FAIL: " + "valid completion should succeed: " + Conversion.expect_text(result["category"])).
end
if result["content"] != "contract response" then
  print("FAIL: " + "completion content extraction failed").
end
if result["usage"]["total_tokens"] != 7 then
  print("FAIL: " + "token usage extraction failed").
end

let malformed_cfg be AI.custom("openai-compatible", "empty-choices", endpoint, "contract-test-key", 5000, 0).
let malformed be AI.chat(malformed_cfg, [AI.message("user", "bad shape")]).
if Conversion.expect_bool(malformed["ok"]) or malformed["category"] != "malformed_response" then
  print("FAIL: " + "malformed response was not rejected").
end

let non_object_cfg be AI.custom("openai-compatible", "non-object", endpoint, "contract-test-key", 5000, 0).
let non_object be AI.chat(non_object_cfg, [AI.message("user", "bad root")]).
if Conversion.expect_bool(non_object["ok"]) or non_object["category"] != "malformed_response" then
  print("FAIL: non-object provider response was not rejected").
end

let invalid_cfg be AI.custom("openai-compatible", "invalid-json", endpoint, "contract-test-key", 5000, 0).
let invalid be AI.chat(invalid_cfg, [AI.message("user", "bad JSON")]).
if Conversion.expect_bool(invalid["ok"]) or invalid["category"] != "malformed_response" then
  print("FAIL: " + "invalid JSON was not rejected").
end

let rate_cfg be AI.custom("openai-compatible", "rate-limit", endpoint, "contract-test-key", 5000, 2).
let rate be AI.chat(rate_cfg, [AI.message("user", "rate limit")]).
if Conversion.expect_bool(rate["ok"]) or rate["category"] != "http" or rate["status"] != 429 then
  print("FAIL: " + "HTTP status and provider error classification failed").
end

let retry_cfg be AI.custom("openai-compatible", "retry-once", endpoint, "contract-test-key", 5000, 1).
let retried be AI.chat(retry_cfg, [AI.message("user", "retry")]).
if not Conversion.expect_bool(retried["ok"]) or retried["content"] != "contract response" then
  print("FAIL: " + "retry after a transient server error failed").
end

let vectors_cfg be AI.custom("openai-compatible", "embedding-model", endpoint, "contract-test-key", 5000, 0).
let embedded be AI.embeddings(vectors_cfg, ["alpha", "beta"]).
if not Conversion.expect_bool(embedded["ok"]) or len(Conversion.expect_list(embedded["embeddings"])) != 2 then
  print("FAIL: " + "embedding response handling failed").
end
if AI.cosine_similarity(Conversion.expect_list(Conversion.expect_list(embedded["embeddings"])[0]), [1.0, 0.0]) < 0.99 then
  print("FAIL: " + "cosine similarity failed").
end

let structured_cfg be AI.custom("openai-compatible", "structured", endpoint, "contract-test-key", 5000, 0).
let structured be AI.structured(structured_cfg, [AI.message("user", "return JSON")], "object").
if not Conversion.expect_bool(structured["ok"]) or structured["data"]["ok"] != true then
  print("FAIL: structured JSON parse and type validation failed").
end
let invalid_structured_cfg be AI.custom("openai-compatible", "invalid-structured", endpoint, "contract-test-key", 5000, 0).
let invalid_structured be AI.structured(invalid_structured_cfg, [AI.message("user", "return JSON")], "object").
if Conversion.expect_bool(invalid_structured["ok"]) or invalid_structured["category"] != "invalid_structured_output" then
  print("FAIL: invalid structured output was not rejected").
end

let tool_cfg be AI.custom("openai-compatible", "tool-model", endpoint, "contract-test-key", 5000, 0).
let offered_tools as List[Any] be [{"type": "function", "function": {"name": "lookup", "description": "Lookup a record", "parameters": {"type": "object", "properties": {}}}}].
let offered be AI.chat_with_tools(tool_cfg, [AI.message("user", "lookup")], offered_tools).
if not Conversion.expect_bool(offered["ok"]) or len(Conversion.expect_list(offered["tool_calls"])) != 1 then
  print("FAIL: tool calls must be returned for explicit application authorization").
end

let slow_cfg be AI.custom("openai-compatible", "slow-timeout", endpoint, "contract-test-key", 1000, 0).
let timed_out be AI.chat(slow_cfg, [AI.message("user", "wait")]).
if Conversion.expect_bool(timed_out["ok"]) or timed_out["category"] != "transport" then
  print("FAIL: request timeout was not surfaced as a transport error").
end

let bad_embedding_cfg be AI.custom("openai-compatible", "bad-embedding", endpoint, "contract-test-key", 5000, 0).
let bad_embedding be AI.embeddings(bad_embedding_cfg, ["invalid vector"]).
if Conversion.expect_bool(bad_embedding["ok"]) or bad_embedding["category"] != "malformed_response" then
  print("FAIL: non-numeric embeddings must be rejected").
end

let label_cfg be AI.custom("openai-compatible", "labeler", endpoint, "contract-test-key", 5000, 0).
let classified be AI.classify(label_cfg, "this input is untrusted", ["positive", "negative"]).
if not Conversion.expect_bool(classified["ok"]) or classified["label"] != "positive" then
  print("FAIL: " + "classification label validation failed").
end

let bad_label_cfg be AI.custom("openai-compatible", "bad-labeler", endpoint, "contract-test-key", 5000, 0).
let bad_label be AI.classify(bad_label_cfg, "untrusted", ["positive", "negative"]).
if Conversion.expect_bool(bad_label["ok"]) or bad_label["category"] != "invalid_output" then
  print("FAIL: unapproved classification output was accepted").
end

if AI.cosine_similarity([1.0], [1.0, 0.0]) != -2.0 or AI.cosine_similarity([0.0], [0.0]) != -2.0 then
  print("FAIL: invalid cosine vectors did not return the documented sentinel").
end

let template be AI.prompt("Hello {name}, today is {day}.", {"name": "Ada", "day": "Friday"}).
if template != "Hello Ada, today is Friday." then
  print("FAIL: " + "prompt template interpolation failed").
end
if not AI.tool_authorized(["read"], "read") or AI.tool_authorized(["read"], "delete") then
  print("FAIL: " + "tool authorization allowlist failed").
end

let docs as List[Any] be ["near", "far"].
let doc_vectors as List[Any] be [[1.0, 0.0], [0.0, 1.0]].
let selected be AI.retrieve([1.0, 0.0], docs, doc_vectors, 1).
if len(selected) != 1 or selected[0]["text"] != "near" then
  print("FAIL: " + "vector retrieval ranking failed").
end
let rag_result be AI.rag(cfg, "Which item is near?", docs, doc_vectors, [1.0, 0.0], 1).
if not Conversion.expect_bool(rag_result["ok"]) or len(Conversion.expect_list(rag_result["retrieved"])) != 1 then
  print("FAIL: retrieval-augmented chat assembly failed").
end
let ingested be AI.ingest_file("tests/sample-document.txt", 8).
if not Conversion.expect_bool(ingested["ok"]) or len(Conversion.expect_list(ingested["chunks"])) < 2 then
  print("FAIL: local document chunking failed").
end

print("POORIA AI provider contract: all checks passed").
