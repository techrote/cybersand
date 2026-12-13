#!/usr/bin/env python3
"""Compare sealed and external Windows preview transports under worker bursts.

The payload is read only. This is an HTTP transport witness, not WASM,
application, browser, persistence or simulation qualification.
"""
from __future__ import annotations

import argparse
import concurrent.futures
import hashlib
import http.client
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import threading
import time


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def inventory(directory: Path) -> dict[str, str]:
    return {str(path.relative_to(directory)).replace('\\', '/'): digest(path.read_bytes())
            for path in sorted(directory.rglob('*')) if path.is_file()}


def reserve_port() -> int:
    with socket.socket() as reserve:
        reserve.bind(('127.0.0.1', 0))
        return int(reserve.getsockname()[1])


def request_script(port: int, expected: bytes, barrier: threading.Barrier | None = None,
                   sent: threading.Event | None = None) -> dict:
    if barrier is not None:
        barrier.wait(timeout=20)
    started = time.monotonic()
    connection = http.client.HTTPConnection('localhost', port, timeout=15)
    result: dict = {'ok': False}
    try:
        connection.request('GET', '/index.js', headers={'Connection': 'close'})
        if sent is not None:
            sent.set()
        response = connection.getresponse()
        # A server cannot turn this bounded script witness into an unbounded read.
        body = response.read(len(expected) + 1)
        content_type = response.getheader('Content-Type', '')
        headers = {name: response.getheader(name) for name in
                   ('Content-Length', 'Cache-Control', 'Cross-Origin-Opener-Policy',
                    'Cross-Origin-Embedder-Policy', 'Cross-Origin-Resource-Policy')}
        result.update(status=response.status, content_type=content_type, headers=headers,
                      bytes=len(body), sha256=digest(body))
        result['ok'] = (response.status == 200 and content_type.split(';', 1)[0] == 'text/javascript'
                        and body == expected and headers['Content-Length'] == str(len(expected))
                        and headers['Cache-Control'] == 'no-store'
                        and headers['Cross-Origin-Opener-Policy'] == 'same-origin'
                        and headers['Cross-Origin-Embedder-Policy'] == 'require-corp'
                        and headers['Cross-Origin-Resource-Policy'] == 'same-origin')
    except Exception as error:
        result['error'] = f'{type(error).__name__}: {error}'
    finally:
        if sent is not None:
            sent.set()
        connection.close()
        result['elapsed_ms'] = (time.monotonic() - started) * 1000
    return result


def burst(port: int, expected: bytes) -> dict:
    barrier = threading.Barrier(32)
    started = time.monotonic()
    with concurrent.futures.ThreadPoolExecutor(max_workers=32) as pool:
        futures = [pool.submit(request_script, port, expected, barrier) for _ in range(32)]
        responses = [future.result(timeout=45) for future in futures]
    return {'scope': '32 simultaneous ordinary GET /index.js requests; no response retries.',
            'ok': all(row['ok'] for row in responses), 'requests': 32,
            'elapsed_ms': (time.monotonic() - started) * 1000, 'responses': responses}


def occupied_eight(port: int, expected: bytes) -> dict:
    """Brief ordinary browser-style preconnections make the old admission limit observable."""
    idle: list[socket.socket] = []
    sent = threading.Event()
    try:
        for _ in range(8):
            idle.append(socket.create_connection(('127.0.0.1', port), timeout=5))
        # Let the acceptor register all eight established connections. They send
        # no malformed request and are explicitly released within this control.
        time.sleep(0.25)
        with concurrent.futures.ThreadPoolExecutor(max_workers=1) as pool:
            future = pool.submit(request_script, port, expected, None, sent)
            if not sent.wait(timeout=5):
                raise RuntimeError('Ninth request was not transmitted within the control interval')
            time.sleep(0.25)
            for client in idle:
                client.close()
            idle.clear()
            response = future.result(timeout=45)
        return {'scope': 'Eight short ordinary preconnections, ninth GET sent, then preconnections released.',
                'idle_connections': 8, 'release_after_request_sent_ms': 250,
                'ok': response['ok'], 'response': response}
    finally:
        for client in idle:
            client.close()


def wait_ready(child: subprocess.Popen, port: int) -> None:
    deadline = time.monotonic() + 45
    while child.poll() is None and time.monotonic() < deadline:
        connection = http.client.HTTPConnection('localhost', port, timeout=2)
        try:
            connection.request('GET', '/', headers={'Connection': 'close'})
            response = connection.getresponse()
            response.read()
            if response.status == 200:
                return
        except OSError:
            pass
        finally:
            connection.close()
        time.sleep(0.2)
    raise RuntimeError('Preview did not become ready within 45 s; original process log retained')


def run_arm(label: str, preview: Path, directory: Path, output: Path, expected: bytes,
            external: bool) -> dict:
    port = reserve_port()
    command = [shutil.which('powershell.exe') or 'powershell.exe', '-NoProfile',
               '-ExecutionPolicy', 'Bypass', '-File', str(preview), '-Port', str(port), '-NoOpen']
    if external:
        command.extend(['-Root', str(directory)])
    preview_bytes = preview.read_bytes()
    retained_preview = output / f'{label}.ps1'
    retained_preview.write_bytes(preview_bytes)
    result: dict = {'label': label, 'command': command, 'preview_path': str(preview),
                    'preview_sha256': digest(preview_bytes), 'retained_preview_path': str(retained_preview),
                    'status': 'running'}
    child = None
    started = time.monotonic()
    try:
        with (output / f'{label}.log').open('w', encoding='utf-8') as log:
            child = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT,
                                     stdin=subprocess.DEVNULL)
            wait_ready(child, port)
            result['parallel_32_gets'] = burst(port, expected)
            result['occupied_eight'] = occupied_eight(port, expected)
            result['status'] = ('passed' if result['parallel_32_gets']['ok']
                                and result['occupied_eight']['ok'] else 'failed')
    except Exception as error:
        result.update(status='failed', error=f'{type(error).__name__}: {error}')
    finally:
        if child is not None and child.poll() is None:
            child.terminate()
            try:
                child.wait(timeout=10)
            except subprocess.TimeoutExpired:
                child.kill()
                child.wait(timeout=5)
        try:
            result['preview_sha256_after'] = digest(preview.read_bytes())
            result['preview_unchanged'] = result['preview_sha256_after'] == result['preview_sha256']
        except OSError as error:
            result.update(preview_unchanged=False, preview_readback_error=str(error))
        if not result['preview_unchanged']:
            result['status'] = 'failed'
        result['elapsed_ms'] = (time.monotonic() - started) * 1000
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory', type=Path, required=True)
    parser.add_argument('--old-preview', type=Path, required=True)
    parser.add_argument('--fixed-preview', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    directory, old, fixed, output = (path.resolve() for path in
                                   (args.directory, args.old_preview, args.fixed_preview, args.output))
    if directory == output or directory in output.parents:
        parser.error('Evidence output must be outside the sealed payload')
    output.mkdir(parents=True, exist_ok=True)
    report: dict = {'schema': 'cybersand-windows-preview-worker-burst-v1', 'status': 'running',
                    'scope': 'Read-only sealed payload; actual Windows PowerShell HTTP transport only. '
                             'No browser, WASM, simulation or storage-restoration qualification.',
                    'harness_sha256': digest(Path(__file__).read_bytes()), 'checks': []}
    before: dict[str, str] | None = None
    try:
        if os.name != 'nt':
            raise RuntimeError('Actual Windows PowerShell execution is required')
        if directory == output or directory in output.parents:
            raise RuntimeError('Evidence output must be outside the sealed payload')
        if old != directory / 'Start-WebPreview.ps1':
            raise RuntimeError('Old negative control must be the original bundled sealed preview')
        if fixed == directory or directory in fixed.parents:
            raise RuntimeError('Corrected transport must remain outside the sealed payload')
        before = inventory(directory)
        seals = dict((name, sha) for sha, name in
                     (line.split('  ', 1) for line in (directory / 'SHA256SUMS').read_text().splitlines()))
        for name in ('index.js', 'Start-WebPreview.ps1'):
            if before.get(name) != seals.get(name):
                raise RuntimeError('Original sealed input differs: ' + name)
        expected = (directory / 'index.js').read_bytes()
        identity = json.loads((directory / 'build-info.json').read_text(encoding='utf-8'))
        report['application'] = {key: identity.get(key) for key in
                                 ('source_commit', 'source_tree', 'profile', 'application_inputs_sha256')}
        report['index_js'] = {'bytes': len(expected), 'sha256': digest(expected)}
        report['old_negative_control'] = run_arm('old-sealed-preview', old, directory, output, expected, False)
        original = report['old_negative_control']
        responses = list(original.get('parallel_32_gets', {}).get('responses', []))
        responses += [original.get('occupied_eight', {}).get('response', {})]
        report['old_503_reproduced'] = any(row.get('status') == 503 for row in responses)
        report['old_negative_scope'] = ('Old result is retained even when timing does not reproduce rejection. '
                                        'Its status does not relax any corrected-server predicate.')
        report['fixed_transport'] = run_arm('fixed-external-preview', fixed, directory, output, expected, True)
        fixed_result = report['fixed_transport']
        report['checks'].extend([
            {'name': 'fixed-32-parallel-exact-javascript-downloads',
             'ok': fixed_result.get('parallel_32_gets', {}).get('ok', False)},
            {'name': 'fixed-short-eight-occupied-burst-admitted',
             'ok': fixed_result.get('occupied_eight', {}).get('ok', False)},
            {'name': 'fixed-preview-source-unchanged',
             'ok': fixed_result.get('preview_unchanged', False)},
        ])
        report['status'] = fixed_result['status']
    except Exception as error:
        report.update(status='failed', error=f'{type(error).__name__}: {error}')
    finally:
        if before is not None:
            unchanged = before == inventory(directory)
            report['checks'].append({'name': 'complete-sealed-payload-unchanged', 'ok': unchanged})
            report['unchanged_application_after_test'] = unchanged
            if not unchanged:
                report['status'] = 'failed'
        (output / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({'status': report['status'], 'old_503_reproduced': report.get('old_503_reproduced'),
                      'checks': report['checks'], 'report': str(output / 'report.json')}, indent=2))
    return 0 if report['status'] == 'passed' else 1


if __name__ == '__main__':
    raise SystemExit(main())
