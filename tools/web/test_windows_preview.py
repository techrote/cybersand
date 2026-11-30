#!/usr/bin/env python3
"""Exercise the bundled Windows launcher as a real owned child process."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import time
import urllib.error
import urllib.request


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if os.name != 'nt':
        parser.error('This qualification requires actual Windows PowerShell')
    directory, output = args.directory.resolve(), args.output.resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    with socket.socket() as reserve:
        reserve.bind(('127.0.0.1', 0))
        port = reserve.getsockname()[1]
    command = [shutil.which('powershell.exe') or 'powershell.exe', '-NoProfile',
               '-ExecutionPolicy', 'Bypass', '-File', str(directory/'Start-WebPreview.ps1'),
               '-Port', str(port), '-NoOpen']
    report = {'schema':'cybersand-windows-preview-v1', 'status':'running', 'checks':[], 'command':command}
    child = None
    try:
        with output.with_suffix('.log').open('w', encoding='utf-8') as log:
            child = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT)
            url = f'http://localhost:{port}/'
            until = time.monotonic()+45
            response = None
            while time.monotonic() < until and child.poll() is None:
                try:
                    response = urllib.request.urlopen(url, timeout=2)
                    break
                except (OSError, urllib.error.URLError):
                    time.sleep(0.2)
            if response is None:
                raise RuntimeError('Bundled preview did not start; original PowerShell output is retained')
            with response:
                if response.read() != (directory/'index.html').read_bytes():
                    raise RuntimeError('Preview returned different HTML bytes')
                for name, expected in [('Cross-Origin-Opener-Policy','same-origin'),
                                       ('Cross-Origin-Embedder-Policy','require-corp'),
                                       ('Cross-Origin-Resource-Policy','same-origin')]:
                    if response.headers.get(name) != expected:
                        raise RuntimeError('Missing isolation header '+name)
            report['checks'].append({'name':'actual-powershell-index-and-isolation', 'ok':True})
            with urllib.request.urlopen(urllib.request.Request(url+'index.wasm', method='HEAD'), timeout=10) as response:
                if response.headers.get_content_type() != 'application/wasm' or int(response.headers['Content-Length']) != (directory/'index.wasm').stat().st_size:
                    raise RuntimeError('WASM MIME type or complete file length differs')
            report['checks'].append({'name':'actual-powershell-wasm-mime-and-size', 'ok':True})
            for target in ['/%2e%2e/outside-cybersand-preview', '/missing-file']:
                try:
                    urllib.request.urlopen(url.rstrip('/')+target, timeout=5)
                    raise RuntimeError('Unexpected successful path '+target)
                except urllib.error.HTTPError as error:
                    if error.code not in (400, 404): raise
            report['checks'].append({'name':'unavailable-and-escaping-paths-refused', 'ok':True})
            report['status'] = 'passed'
    except Exception as error:
        report.update(status='failed', error=str(error))
    finally:
        if child is not None and child.poll() is None:
            child.terminate()
            child.wait(timeout=10)
        output.write_text(json.dumps(report, indent=2)+'\n', encoding='utf-8')
    print(json.dumps(report, indent=2))
    return 0 if report['status'] == 'passed' else 1


if __name__ == '__main__':
    raise SystemExit(main())
