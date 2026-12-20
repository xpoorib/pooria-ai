# Local-only RAG demonstration. Requires an Ollama server with compatible
# /v1/chat/completions and /v1/embeddings support and two suitable models.
# No remote provider is contacted by these Ollama defaults.
use "../src/AI.por".
use Files.
use Conversion.

let chat_model as Text be Files.env_or("POORIA_OLLAMA_CHAT_MODEL", "qwen2.5:3b").
let embedding_model as Text be Files.env_or("POORIA_OLLAMA_EMBEDDING_MODEL", "nomic-embed-text").
let chat_client be AI.configure("ollama", chat_model).
let embedding_client be AI.configure("ollama", embedding_model).
let document_path as Text be Files.env_or("POORIA_AI_DOCUMENT", "tests/sample-document.txt").
let ingested be AI.ingest_file(document_path, 700).
if not Conversion.expect_bool(ingested["ok"]) then
  print("Local document error: " + Conversion.expect_text(ingested["message"])).
else
  let chunks as List[Any] be Conversion.expect_list(ingested["chunks"]).
  let indexed be AI.embeddings(embedding_client, chunks).
  if not Conversion.expect_bool(indexed["ok"]) then
    print("Embedding request error: " + Conversion.expect_text(indexed["category"])).
  else
    let question as Text be "What does this document say about document ingestion?".
    let query_result be AI.embeddings(embedding_client, [question]).
    if not Conversion.expect_bool(query_result["ok"]) then
      print("Query embedding error: " + Conversion.expect_text(query_result["category"])).
    else
      let vectors as List[Any] be Conversion.expect_list(indexed["embeddings"]).
      let query_vectors as List[Any] be Conversion.expect_list(query_result["embeddings"]).
      let answer be AI.rag(chat_client, question, chunks, vectors, Conversion.expect_list(query_vectors[0]), 3).
      if Conversion.expect_bool(answer["ok"]) then
        print(answer["content"]).
      else
        print("RAG chat error: " + Conversion.expect_text(answer["category"])).
      end
    end
  end
end
