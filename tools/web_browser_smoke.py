#!/usr/bin/env python3
"""Run a real Firefox/Chromium process against a sealed, loopback-served export.

The preview server and browser are children of one invocation, including in
isolated execution environments. HTTP availability alone never passes this gate.
"""
from __future__ import annotations

import argparse
from functools import partial
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import shutil
import subprocess
import threading
import tempfile

from package_web import verify_export
from serve_web import WebHandler

ROOT = Path(__file__).resolve().parents[1]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--browser',choices=('chromium','firefox'),required=True)
    parser.add_argument('--executable',type=Path)
    parser.add_argument('--headed',action='store_true')
    parser.add_argument('--observe-only',action='store_true',help='Diagnostic launcher observation; never a complete pass')
    parser.add_argument('--scenario',choices=('workbench','persistence','tools'),default='workbench')
    parser.add_argument('--residency-probe',action='store_true')
    parser.add_argument('--memory-probe',action='store_true')
    parser.add_argument('--render-quality',choices=('detailed','efficient'))
    parser.add_argument('--timeout-seconds',type=int,default=300)
    args = parser.parse_args()
    if args.timeout_seconds < 30 or args.timeout_seconds > 1800:
        parser.error('Browser deadline must be between 30 and 1800 seconds')
    directory, output = args.directory.resolve(), args.output.resolve()
    if (output/'report.json').exists(): parser.error('Use a fresh evidence output directory')
    output.mkdir(parents=True,exist_ok=True)
    identity = verify_export(directory)
    (output/'served-build-info.json').write_text(json.dumps(identity,indent=2)+'\n')
    # Concurrent compiler/export work must not replace PCK/WASM midway through
    # a cold/warm qualification. Seal a private copy and verify it independently.
    snapshot = tempfile.TemporaryDirectory(prefix='cybersand-browser-export-')
    served = Path(snapshot.name)/'export'
    shutil.copytree(directory,served)
    if verify_export(served) != identity:
        snapshot.cleanup()
        raise ValueError('Export changed while preparing the browser source snapshot')
    access = (output/'http.log').open('w',encoding='utf-8')
    class LoggedHandler(WebHandler):
        def log_message(self, format, *values):
            access.write(f'{self.log_date_time_string()} {format % values}\n')
            access.flush()
    server = ThreadingHTTPServer(('127.0.0.1',0),partial(LoggedHandler,directory=str(served)))
    thread = threading.Thread(target=server.serve_forever,daemon=True)
    thread.start()
    command = [shutil.which('node') or 'node',str(ROOT/'tools/web/browser_smoke.mjs'),
               '--url',f'http://127.0.0.1:{server.server_port}/','--output',str(output),
               '--browser',args.browser,'--timeout-ms',str(args.timeout_seconds*1000),'--scenario',args.scenario]
    if args.executable: command += ['--executable',str(args.executable.resolve())]
    if args.headed: command += ['--headed','true']
    if args.observe_only: command += ['--observe-only','true']
    if args.residency_probe: command += ['--residency-probe','true']
    if args.memory_probe: command += ['--memory-probe','true']
    if args.render_quality: command += ['--render-quality',args.render_quality]
    (output/'process.json').write_text(json.dumps({'command':command,'served_directory':str(directory)},indent=2)+'\n')
    try:
        with (output/'process.log').open('w',encoding='utf-8') as log:
            result = subprocess.run(command,stdout=log,stderr=subprocess.STDOUT,timeout=args.timeout_seconds+60)
        print((output/'process.log').read_text(encoding='utf-8'))
        if not (output/'report.json').is_file():
            print('Browser process supplied no structured report; see retained process.log')
            return 1
        report = json.loads((output/'report.json').read_text())
        if report.get('build_info') != identity:
            print('Served source identity mismatch')
            return 1
        return result.returncode
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=5)
        access.close()
        snapshot.cleanup()


if __name__ == '__main__': raise SystemExit(main())
