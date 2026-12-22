import json
import os
import sys
import threading
import time
import urllib.parse
import webbrowser
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

PORT = 8000
MAX_EVENTS = 200

if getattr(sys, "frozen", False):
    ROOT_DIR = os.path.dirname(sys.executable)
else:
    ROOT_DIR = os.path.dirname(os.path.abspath(__file__))

CFG_FILE = os.path.join(ROOT_DIR, "tikfinity_cfg.json")

lock = threading.Lock()
events = []
seq = 0
latest_tikfinity_cfg = None

if os.path.isfile(CFG_FILE):
    try:
        with open(CFG_FILE, "r", encoding="utf-8") as f:
            latest_tikfinity_cfg = json.load(f)
        print(f"Loaded saved TikFinity config from {CFG_FILE}")
    except Exception as e:
        print(f"Warning: Could not parse {CFG_FILE}: {e}")


class SnowmanHandler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=ROOT_DIR, **kwargs)

    def log_message(self, format, *args):
        pass

    def _send_cors_headers(self):
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type")

    def do_OPTIONS(self):
        self.send_response(204)
        self._send_cors_headers()
        self.end_headers()

    def do_POST(self):
        global seq, latest_tikfinity_cfg
        parsed = urllib.parse.urlparse(self.path)
        if parsed.path != "/api/push":
            self.send_error(404)
            return

        length = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(length).decode("utf-8", errors="replace")
        try:
            obj = json.loads(body)
            payload = obj.get("payload")
            with lock:
                if isinstance(payload, dict) and payload.get("type") == "tikfinity_cfg":
                    latest_tikfinity_cfg = payload
                    try:
                        with open(CFG_FILE, "w", encoding="utf-8") as f:
                            json.dump(latest_tikfinity_cfg, f, indent=2)
                    except Exception:
                        pass
                seq += 1
                events.append({
                    "seq": seq,
                    "senderId": obj.get("senderId"),
                    "payload": payload,
                })
                if len(events) > MAX_EVENTS:
                    events.pop(0)
                cur_seq = seq

            resp = json.dumps({"ok": True, "seq": cur_seq}).encode("utf-8")
            self.send_response(200)
            self._send_cors_headers()
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(resp)))
            self.end_headers()
            self.wfile.write(resp)
        except Exception:
            self.send_response(400)
            self._send_cors_headers()
            self.end_headers()

    def do_GET(self):
        parsed = urllib.parse.urlparse(self.path)
        if parsed.path == "/api/poll":
            qs = urllib.parse.parse_qs(parsed.query)
            try:
                since = int(qs.get("since", ["0"])[0])
            except ValueError:
                since = 0

            with lock:
                new_events = []
                if since == 0 and latest_tikfinity_cfg is not None:
                    new_events.append({
                        "seq": 0,
                        "senderId": "server",
                        "payload": latest_tikfinity_cfg,
                    })
                for ev in events:
                    if ev["seq"] > since:
                        new_events.append(ev)
                cur_seq = seq

            resp = json.dumps({"latest": cur_seq, "events": new_events}).encode("utf-8")
            self.send_response(200)
            self._send_cors_headers()
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(resp)))
            self.end_headers()
            self.wfile.write(resp)
            return

        if parsed.path == "/":
            index_path = os.path.join(ROOT_DIR, "index.html")
            if not os.path.isfile(index_path) and os.path.isfile(os.path.join(ROOT_DIR, "index-v6.html")):
                self.path = "/index-v6.html"
            else:
                self.path = "/index.html"

        super().do_GET()


def start_server():
    server = ThreadingHTTPServer(("127.0.0.1", PORT), SnowmanHandler)
    print(f"Snowman local server running at http://localhost:{PORT}/")
    server.serve_forever()


def main():
    t = threading.Thread(target=start_server, daemon=True)
    t.start()
    time.sleep(0.35)

    index_file = "index.html" if os.path.isfile(os.path.join(ROOT_DIR, "index.html")) else "index-v6.html"
    url = f"http://localhost:{PORT}/{index_file}"

    try:
        import webview
        webview.create_window("Build a Snowman — LIVE Control Panel", url, width=920, height=820)
        webview.start()
    except ImportError:
        webbrowser.open(url)
        try:
            while True:
                time.sleep(1)
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
