#!/bin/sh
# Wanderlust in the browser. Hands the page out to this computer alone, and opens it.
cd "$(dirname "$0")/page" || exit 1
if ! curl -s -o /dev/null http://localhost:8765/renderer.js; then
  # Asked each time whether a file has changed, so that a new version is seen at once.
  nohup python3 -c '
from http.server import SimpleHTTPRequestHandler as H, ThreadingHTTPServer as S
class Page(H):
    def end_headers(self):
        self.send_header("Cache-Control", "no-cache"); super().end_headers()
    def log_message(self, *a): pass
S(("127.0.0.1", 8765), Page).serve_forever()' >/dev/null 2>&1 &
  sleep 1
fi
[ "$1" = quiet ] || open "http://localhost:8765/"
