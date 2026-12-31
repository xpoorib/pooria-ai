#!/usr/bin/env python3
"""Run POORIA AI's contract tests against a local, explicitly fake provider."""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import time
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REQUESTS: list[dict] = []
OBSERVED_HEADERS: list[dict[str, str]] = []
RETRY_COUNT = 0
RATE_RETRY_COUNT = 0
EMBED_RETRY_COUNT = 0
RATE_RETRY_TIMES: list[float] = []
EMBED_RETRY_TIMES: list[float] = []


class ProviderDouble(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, _fmt: str, *_args: object) -> None:
        pass

    def respond(self, status: int, body: bytes, content_type: str = "application/json") -> None:
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_POST(self) -> None:  # noqa: N802 - stdlib handler API
        global RETRY_COUNT, RATE_RETRY_COUNT, EMBED_RETRY_COUNT
        size = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(size)
        try:
            payload = json.loads(raw)
        except (UnicodeDecodeError, json.JSONDecodeError):
            self.respond(400, b'{"error":{"message":"invalid test request"}}')
            return
        REQUESTS.append(payload)
        OBSERVED_HEADERS.append({key.lower(): value for key, value in self.headers.items()})
        if self.headers.get("Authorization") != "Bearer contract-test-key":
            self.respond(401, b'{"error":{"message":"test authorization missing"}}')
            return
        if self.path.endswith("/embeddings"):
            if payload.get("model") == "embedding-retry":
                EMBED_RETRY_TIMES.append(time.monotonic())
                EMBED_RETRY_COUNT += 1
                if EMBED_RETRY_COUNT == 1:
                    self.send_response(429)
                    self.send_header("Retry-After", "1")
                    self.send_header("Content-Length", "33")
                    self.end_headers()
                    self.wfile.write(b'{"error":{"message":"slow down"}}')
                    return
            if payload.get("model") == "bad-embedding":
                self.respond(200, b'{"data":[{"embedding":["not-a-number"]}]}')
                return
            self.respond(200, json.dumps({
                "data": [
                    {"index": 0, "embedding": [1.0, 0.0]},
                    {"index": 1, "embedding": [0.0, 1.0]},
                ],
                "usage": {"prompt_tokens": 2, "total_tokens": 2},
            }).encode())
            return
        model = payload.get("model")
        if model == "secret-echo":
            self.respond(200, json.dumps({"choices": [{"message": {"role": "assistant", "content": "contract-test-key"}}]}).encode())
        elif model == "secret-error":
            self.respond(400, b'{"error":{"message":"contract-test-key rejected"}}')
        elif model == "rate-retry":
            RATE_RETRY_TIMES.append(time.monotonic())
            RATE_RETRY_COUNT += 1
            if RATE_RETRY_COUNT == 1:
                self.send_response(429)
                self.send_header("Retry-After", "1")
                body = b'{"error":{"message":"slow down"}}'
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)
                return
            self.respond(200, json.dumps({"choices": [{"message": {"role": "assistant", "content": "rate recovered"}}]}).encode())
        elif model == "openrouter-contract" and (
            self.headers.get("HTTP-Referer") != "https://github.com/xpoorib/pooria-ai"
            or self.headers.get("X-Title") != "POORIA AI"
        ):
            self.respond(400, b'{"error":{"message":"OpenRouter metadata missing"}}')
        elif model == "invalid-json":
            self.respond(200, b"not-json", "text/plain")
        elif model == "empty-choices":
            self.respond(200, b'{"choices":[]}')
        elif model == "non-object":
            self.respond(200, b'[1,2,3]')
        elif model == "rate-limit":
            self.respond(429, b'{"error":{"message":"test rate limit"}}')
        elif model == "retry-once":
            RETRY_COUNT += 1
            if RETRY_COUNT == 1:
                self.respond(503, b'{"error":{"message":"temporary test outage"}}')
                return
            self.respond(200, json.dumps({"choices": [{"message": {"role": "assistant", "content": "contract response"}}]}).encode())
        elif model in ("labeler", "bad-labeler"):
            label = "positive" if model == "labeler" else "unapproved"
            self.respond(200, json.dumps({
                "choices": [{"message": {"role": "assistant", "content": label}}],
                "usage": {"total_tokens": 3},
            }).encode())
        elif model == "structured":
            self.respond(200, json.dumps({
                "choices": [{"message": {"role": "assistant", "content": '{"ok":true}'}}],
            }).encode())
        elif model == "invalid-structured":
            self.respond(200, json.dumps({
                "choices": [{"message": {"role": "assistant", "content": "not JSON"}}],
            }).encode())
        elif model == "tool-model":
            self.respond(200, json.dumps({
                "choices": [{"message": {"role": "assistant", "content": None, "tool_calls": [{"id": "call_test", "type": "function", "function": {"name": "lookup", "arguments": '{"q":"test"}'}}]}}],
            }).encode())
        elif model == "bad-tool-model":
            self.respond(200, b'{"choices":[{"message":{"content":null,"tool_calls":"execute this"}}]}')
        elif model == "bad-tool-args":
            self.respond(200, b'{"choices":[{"message":{"content":null,"tool_calls":[{"type":"function","function":{"name":"lookup","arguments":"not-json"}}]}}]}')
        elif model == "slow-timeout":
            time.sleep(2.2)
            try:
                self.respond(200, b'{"choices":[{"message":{"content":"too late"}}]}')
            except (BrokenPipeError, ConnectionResetError):
                pass
        else:
            self.respond(200, json.dumps({
                "choices": [{"message": {"role": "assistant", "content": "contract response"}}],
                "usage": {"prompt_tokens": 4, "completion_tokens": 3, "total_tokens": 7},
            }).encode())


def main() -> int:
    por = os.environ.get("POR_BIN") or shutil.which("por")
    if not por:
        print("provider contract tests need the upstream POORIA `por` executable (set POR_BIN)", file=sys.stderr)
        return 2
    server = ThreadingHTTPServer(("127.0.0.1", 0), ProviderDouble)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    env = os.environ.copy()
    env["AI_TEST_URL"] = f"http://127.0.0.1:{server.server_port}/v1"
    try:
        run = subprocess.run(
            [por, "run", str(ROOT / "tests" / "provider_contract.pooria")],
            cwd=ROOT,
            env=env,
            text=True,
            capture_output=True,
            timeout=45,
            check=False,
        )
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=2)
    if run.stdout:
        print(run.stdout, end="")
    if run.stderr:
        print(run.stderr, end="", file=sys.stderr)
    if run.returncode:
        return run.returncode
    if "FAIL:" in run.stdout:
        print("POORIA contract assertions reported failure", file=sys.stderr)
        return 1
    if RETRY_COUNT != 2:
        print(f"expected one 503 retry (2 requests), got {RETRY_COUNT}", file=sys.stderr)
        return 1
    if RATE_RETRY_COUNT != 2 or EMBED_RETRY_COUNT != 2:
        print(f"expected bounded 429 retry for chat and embeddings; got {RATE_RETRY_COUNT} and {EMBED_RETRY_COUNT}", file=sys.stderr)
        return 1
    if len(RATE_RETRY_TIMES) != 2 or RATE_RETRY_TIMES[1] - RATE_RETRY_TIMES[0] < 0.8:
        print("chat retry did not honor the one-second Retry-After header", file=sys.stderr)
        return 1
    if len(EMBED_RETRY_TIMES) != 2 or EMBED_RETRY_TIMES[1] - EMBED_RETRY_TIMES[0] < 0.8:
        print("embedding retry did not honor the one-second Retry-After header", file=sys.stderr)
        return 1
    if any(headers.get("authorization") != "Bearer contract-test-key" for headers in OBSERVED_HEADERS):
        print("provider requests did not carry the expected test-only bearer credential", file=sys.stderr)
        return 1
    if not REQUESTS or any(item.get("stream") is not False for item in REQUESTS if "input" not in item):
        print("chat requests must explicitly disable unsupported streaming", file=sys.stderr)
        return 1
    print(f"provider contract test double observed {len(REQUESTS)} requests; no external provider used")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
