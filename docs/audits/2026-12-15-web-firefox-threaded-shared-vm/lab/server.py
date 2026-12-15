"""Lab server: static files with COOP/COEP (cross-origin isolation) and a
POST /report sink writing JSON lines. Diagnostic only."""
import http.server, json, sys, os, threading
ROOT, OUT, PORT = sys.argv[1], sys.argv[2], int(sys.argv[3])
HOLD = {'on': False, 'event': threading.Event()}
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(s, *a, **k): super().__init__(*a, directory=ROOT, **k)
    def end_headers(s):
        s.send_header('Cross-Origin-Opener-Policy', 'same-origin')
        s.send_header('Cross-Origin-Embedder-Policy', 'require-corp')
        s.send_header('Cross-Origin-Resource-Policy', 'same-origin')
        s.send_header('Cache-Control', 'no-store')
        super().end_headers()
    def do_GET(s):
        # Lab: while hold is on, index.wasm requests wait and are then dropped
        # (mirrors the probe's withheld-then-aborted independent context).
        if s.path.split('?')[0].endswith('/index.wasm') and HOLD['on']:
            HOLD['event'].wait(120); s.close_connection = True
            try: s.connection.shutdown(2)
            except Exception: pass
            return
        return super().do_GET()
    def do_POST(s):
        if s.path.startswith('/hold/'):
            on = s.path.endswith('/on'); HOLD['on'] = on
            if on: HOLD['event'].clear()
            else: HOLD['event'].set()
            s.send_response(204); s.end_headers(); return
        n = int(s.headers.get('Content-Length', 0)); body = s.rfile.read(n)
        with open(OUT, 'ab') as f: f.write(body + b'\n')
        s.send_response(204); s.end_headers()
    def log_message(s, *a): pass
http.server.ThreadingHTTPServer(('127.0.0.1', PORT), H).serve_forever()
