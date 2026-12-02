#!/usr/bin/env python3
"""Serve a Godot Web export over loopback HTTP using Python 3.10+."""
from __future__ import annotations

import argparse
import json
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import threading
import time
import webbrowser


class WebHandler(SimpleHTTPRequestHandler):
    extensions_map = {**SimpleHTTPRequestHandler.extensions_map,
                      '.wasm': 'application/wasm', '.pck': 'application/octet-stream'}
    isolation_headers = True

    def do_GET(self):
        if self.path.split('?', 1)[0] == '/__cybersand_health':
            data = json.dumps({'server': 'cybersand-web-preview-v1',
                               'cross_origin_isolation_headers': self.isolation_headers}).encode('utf-8')
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.send_header('Content-Length', str(len(data)))
            self.end_headers()
            self.wfile.write(data)
            return
        super().do_GET()

    def list_directory(self, path):
        self.send_error(404, 'Directory listing is disabled')
        return None

    def translate_path(self, path):
        # A preview export is a closed set of regular files. A symlink must not
        # expose an unrelated owner directory through the local HTTP server.
        translated = Path(super().translate_path(path))
        root = Path(self.directory).resolve()
        if not translated.resolve().is_relative_to(root):
            return str(root / '__refused_path__')
        return str(translated)

    def end_headers(self):
        if self.isolation_headers:
            self.send_header('Cross-Origin-Opener-Policy', 'same-origin')
            self.send_header('Cross-Origin-Embedder-Policy', 'require-corp')
            self.send_header('Cross-Origin-Resource-Policy', 'same-origin')
        self.send_header('Cache-Control', 'no-store')
        super().end_headers()


def main(default_directory: Path | None = None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory', type=Path, default=default_directory or Path(__file__).resolve().parent)
    parser.add_argument('--port', type=int, default=8000)
    parser.add_argument('--bind', default='127.0.0.1')
    parser.add_argument('--open', action='store_true')
    parser.add_argument('--without-isolation', action='store_true',
                        help='Test ordinary static hosting without COOP/COEP; threaded exports must refuse startup')
    parser.add_argument('--duration', type=float, default=0,
                        help='Stop after this many seconds; 0 serves until Ctrl+C')
    parser.add_argument('--ready-file', type=Path,
                        help='Write the actual bound loopback URL for test orchestration')
    args = parser.parse_args()
    directory = args.directory.resolve()
    for filename in ('index.html', 'index.js', 'index.wasm', 'index.pck'):
        if not (directory / filename).is_file():
            parser.error(f'Incomplete export: missing {directory / filename}')
    class PreviewHandler(WebHandler):
        isolation_headers = not args.without_isolation
    server = ThreadingHTTPServer((args.bind, args.port), partial(PreviewHandler, directory=str(directory)))
    url = f'http://{args.bind}:{server.server_port}/'
    print(f'Serving {directory}\n{url}\nPress Ctrl+C to stop.', flush=True)
    if args.ready_file:
        args.ready_file.parent.mkdir(parents=True, exist_ok=True)
        args.ready_file.write_text(json.dumps({'url': url, 'directory': str(directory),
                                              'started_unix': time.time()}) + '\n', encoding='utf-8')
    if args.open:
        threading.Timer(0.2, webbrowser.open, args=(url,)).start()
    if args.duration > 0:
        stopper = threading.Timer(args.duration, server.shutdown)
        stopper.daemon = True
        stopper.start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == '__main__':
    main()
