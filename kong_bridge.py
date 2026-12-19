#!/usr/bin/env python3
"""KONG Bridge: local HTTP queue between the KONG AI page and Roblox Studio plugin."""
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
from collections import deque
import json, threading, time, os

ROOT = Path(__file__).resolve().parent
QUEUE = deque()
LOCK = threading.Lock()
PLUGIN_LAST_SEEN = 0.0
RESULTS = deque(maxlen=30)

class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(ROOT), **kwargs)

    def end_headers(self):
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type")
        super().end_headers()

    def do_OPTIONS(self):
        self.send_response(204)
        self.end_headers()

    def send_json(self, obj, status=200):
        data = json.dumps(obj, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        global PLUGIN_LAST_SEEN
        if self.path == "/api/status":
            self.send_json({
                "bridge": True,
                "pluginConnected": time.time() - PLUGIN_LAST_SEEN < 8,
                "recentResults": list(RESULTS)[-5:]
            })
        elif self.path == "/api/next":
            PLUGIN_LAST_SEEN = time.time()
            with LOCK:
                item = QUEUE.popleft() if QUEUE else None
            self.send_json({"command": item})
        elif self.path == "/" or self.path == "/kong_ai.html":
            self.path = "/kong_ai.html"
            super().do_GET()
        else:
            super().do_GET()

    def do_POST(self):
        global PLUGIN_LAST_SEEN
        length = int(self.headers.get("Content-Length", "0"))
        if length > 1_000_000:
            return self.send_json({"error": "Request too large"}, 413)
        try:
            payload = json.loads(self.rfile.read(length).decode("utf-8"))
        except Exception:
            return self.send_json({"error": "Invalid JSON"}, 400)

        if self.path == "/api/command":
            allowed = {"create_part", "create_model", "insert_script"}
            if payload.get("type") not in allowed:
                return self.send_json({"error": "Unsupported command"}, 400)
            if payload["type"] == "insert_script":
                source = payload.get("source", "")
                if not isinstance(source, str) or not source.strip() or len(source) > 100_000:
                    return self.send_json({"error": "Script source is empty or too large"}, 400)
                if payload.get("parent") not in {"ServerScriptService", "Workspace", "StarterPlayerScripts"}:
                    return self.send_json({"error": "Invalid script parent"}, 400)
            with LOCK:
                QUEUE.append(payload)
            self.send_json({"queued": True, "queueLength": len(QUEUE)})
        elif self.path == "/api/result":
            PLUGIN_LAST_SEEN = time.time()
            RESULTS.append({"time": time.strftime("%H:%M:%S"), "result": payload})
            self.send_json({"ok": True})
        else:
            self.send_json({"error": "Not found"}, 404)

if __name__ == "__main__":
    os.chdir(ROOT)
    print("KONG Bridge запущен: http://127.0.0.1:8765")
    print("Не закрывай это окно, пока используешь интеграцию.")
    try:
        ThreadingHTTPServer(("127.0.0.1", 8765), Handler).serve_forever()
    except KeyboardInterrupt:
        print("\nKONG Bridge остановлен.")
