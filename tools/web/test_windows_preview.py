#!/usr/bin/env python3
"""Exercise the Windows launcher with actual or explicitly synthetic sealed files."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
import zipfile


def reserve_port() -> int:
    with socket.socket() as reserve:
        reserve.bind(('127.0.0.1', 0))
        return reserve.getsockname()[1]


def expect_package_refusal(folder: Path, output: Path, label: str, reason: str) -> dict:
    """Actually launch the copied PowerShell server; refusal must precede HTTP."""
    port = reserve_port()
    command = [shutil.which('powershell.exe') or 'powershell.exe', '-NoProfile',
               '-ExecutionPolicy', 'Bypass', '-File', str(folder/'Start-WebPreview.ps1'),
               '-Port', str(port), '-NoOpen']
    log_path = output.parent/(output.stem+'-'+label+'.log')
    child = None
    started = time.monotonic()
    try:
        with log_path.open('w',encoding='utf-8') as log:
            child = subprocess.Popen(command,stdout=log,stderr=subprocess.STDOUT,cwd=folder.parent)
            deadline = started+30
            while child.poll() is None and time.monotonic()<deadline:
                try:
                    with urllib.request.urlopen(f'http://localhost:{port}/',timeout=.5):
                        raise RuntimeError('Damaged evaluator began serving HTTP: '+label)
                except (OSError,urllib.error.URLError):
                    pass
                time.sleep(.05)
            if child.poll() is None:
                raise RuntimeError('Damaged evaluator did not terminate with its refusal: '+label)
            code = child.returncode
        original = log_path.read_bytes()
        text = original.decode('utf-8',errors='replace')
        if code == 0 or re.search(reason,text,re.IGNORECASE) is None:
            raise RuntimeError('Wrong package refusal for '+label+': '+text[-3000:])
        return {'name':'actual-powershell-'+label+'-refused-before-http','ok':True,
                'exit_code':code,'log':log_path.name,'log_sha256':hashlib.sha256(original).hexdigest(),
                'elapsed_ms':(time.monotonic()-started)*1000}
    finally:
        if child is not None and child.poll() is None:
            child.terminate()
            child.wait(timeout=10)


def qualify_package_refusals(directory: Path, output: Path, checks: list[dict]) -> None:
    """Mutate one owned disposable copy, leaving the delivered package intact."""
    with tempfile.TemporaryDirectory(prefix='web-preview-package-refusal-',dir=directory.parent) as temporary:
        root = Path(temporary)
        copied = root/'extracted-evaluator'
        shutil.copytree(directory,copied)
        identity = json.loads((copied/'build-info.json').read_text(encoding='utf-8'))
        native = copied/identity['water_runtime']['artifact']
        original_size = native.stat().st_size
        with native.open('ab') as stream: stream.write(b'\nowned-damaged-native-control\n')
        try:
            checks.append(expect_package_refusal(copied,output,'damaged-native','checksum'))
        finally:
            with native.open('r+b') as stream: stream.truncate(original_size)

        withheld = root/'withheld-side-module'
        (copied/'index.side.wasm').rename(withheld)
        try:
            checks.append(expect_package_refusal(copied,output,'missing-side-module','required file|missing|incomplete'))
        finally:
            withheld.rename(copied/'index.side.wasm')

        def resealed_json_refusal(label: str, replacements: dict, reason: str) -> None:
            # Re-seal changed JSON so checksum failure cannot masquerade as
            # evidence that the separate declaration checks worked.
            manifest_path = copied/'SHA256SUMS'
            original_manifest = manifest_path.read_bytes()
            original_files = {name:(copied/name).read_bytes() for name in replacements}
            try:
                digests = {}
                for name,value in replacements.items():
                    changed = (json.dumps(value,indent=2)+'\n').encode()
                    (copied/name).write_bytes(changed)
                    digests[name] = hashlib.sha256(changed).hexdigest()
                lines = []
                for line in original_manifest.decode('utf-8').splitlines():
                    old_digest,name = line.split('  ',1)
                    lines.append(digests.get(name,old_digest)+'  '+name+'\n')
                manifest_path.write_text(''.join(lines),encoding='utf-8')
                checks.append(expect_package_refusal(copied,output,label,reason))
            finally:
                for name,data in original_files.items(): (copied/name).write_bytes(data)
                manifest_path.write_bytes(original_manifest)

        changed_source = ('b' if identity['source_commit']!='b'*40 else 'c')*40
        resealed_json_refusal('resealed-source-mismatch',
            {'build-info.json':{**identity,'source_commit':changed_source}},'identity|source')

        shell = {**identity['browser_shell'],'assets':'cybersand-browser.js|cybersand-browser.css'}
        resealed_json_refusal('resealed-scalar-shell-assets',
            {'build-info.json':{**identity,'browser_shell':shell}},'browser shell')

        application = json.loads((copied/'web-application-source.json').read_text(encoding='utf-8'))
        resealed_json_refusal('resealed-application-dirty-type',
            {'build-info.json':{**identity,'has_local_changes':False},
             'web-application-source.json':{**application,'has_local_changes':0}},
            'local.change|dirty|identity')


def create_synthetic_evaluator(destination: Path, profile: str) -> Path:
    """Package the maintained delivery fixture; do not define another manifest format."""
    source = str(Path(__file__).resolve().parent)
    if source not in sys.path: sys.path.insert(0,source)
    from test_web_delivery import WebDeliveryTests, package

    fixture = WebDeliveryTests()
    fixture.setUp()
    try:
        fixture.set_profile(profile)
        fixture.add_shell()
        destination.mkdir(parents=True,exist_ok=True)
        archive = destination/'synthetic-evaluator.zip'
        package(fixture.export,archive)
        with zipfile.ZipFile(archive) as source_zip:
            source_zip.extractall(destination)
        return destination/('CyberSand-Web-'+profile)
    finally:
        fixture.tearDown()


def run_preview(directory: Path, output: Path, synthetic: bool = False) -> int:
    port = reserve_port()
    command = [shutil.which('powershell.exe') or 'powershell.exe', '-NoProfile',
               '-ExecutionPolicy', 'Bypass', '-File', str(directory/'Start-WebPreview.ps1'),
               '-Port', str(port), '-NoOpen']
    scope = ('Synthetic sealed transport/identity fixture through actual Windows PowerShell HTTP/refusal checks. '
             'No Godot, WASM execution, native World, browser gameplay or owner acceptance.'
             if synthetic else
             'Actual extracted evaluator payload through Windows PowerShell HTTP/refusal checks; browser execution is separate.')
    report = {'schema':'cybersand-windows-preview-v1', 'status':'running',
              'synthetic_fixture':synthetic, 'scope':scope, 'checks':[], 'command':command}
    child = None
    outside = None
    try:
        identity = json.loads((directory/'build-info.json').read_text(encoding='utf-8'))
        # Use an existing, owned sibling so a missing file cannot accidentally
        # make an escaping path look safely refused. Windows may reject encoded
        # traversal with 403 before the preview's own 404 response is reached.
        outside = tempfile.TemporaryDirectory(prefix='web-preview-boundary-', dir=directory.parent)
        outside_path = Path(outside.name) / 'outside.txt'
        outside_bytes = b'CyberSand owned preview boundary witness\n'
        outside_path.write_bytes(outside_bytes)
        report['outside_fixture_sha256'] = hashlib.sha256(outside_bytes).hexdigest()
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
            shell_files = [('cybersand-browser.css','text/css'),('cybersand-browser.js','text/javascript')]
            lab = identity.get('browser_shell', {}).get('ux_lab')
            if lab:
                shell_files += [(name, 'text/css' if name.endswith('.css') else 'text/javascript')
                                for name in lab['assets']]
            for name,expected in shell_files:
                with urllib.request.urlopen(url+name+'?v=source-bound-preview',timeout=10) as response:
                    data = response.read()
                    if response.headers.get_content_type()!=expected or data!=(directory/name).read_bytes():
                        raise RuntimeError('Browser shell MIME or served bytes differ: '+name)
                    if response.headers.get('Cache-Control')!='no-store':
                        raise RuntimeError('Browser shell must not retain a stale cached version: '+name)
                report['checks'].append({'name':'actual-powershell-shell-'+name+'-mime-and-bytes',
                    'ok':True,'sha256':hashlib.sha256(data).hexdigest()})
            requests = [
                ('/%2e%2e/' + Path(outside.name).name + '/outside.txt',
                 {400, 403, 404}, 'actual-powershell-existing-sibling-refused'),
                ('/missing-' + Path(outside.name).name, {404},
                 'actual-powershell-missing-file-refused'),
            ]
            for target, expected_codes, name in requests:
                try:
                    with urllib.request.urlopen(url.rstrip('/')+target, timeout=5):
                        raise RuntimeError('Unexpected successful path '+target)
                except urllib.error.HTTPError as error:
                    body = error.read(8192)
                    if error.code not in expected_codes or outside_bytes in body:
                        raise RuntimeError('Unexpected refusal response for '+target+
                                           ': HTTP '+str(error.code)) from error
                    report['checks'].append({'name':name, 'ok':True,
                        'http_status':error.code, 'target':target,
                        'response_body_sha256':hashlib.sha256(body).hexdigest()})
            # Preserve earlier positive checks if a later control fails.
            qualify_package_refusals(directory,output,report['checks'])
            report['status'] = 'passed'
    except Exception as error:
        report.update(status='failed', error=str(error))
    finally:
        if child is not None and child.poll() is None:
            child.terminate()
            child.wait(timeout=10)
        if outside is not None:
            outside.cleanup()
        output.write_text(json.dumps(report, indent=2)+'\n', encoding='utf-8')
    print(json.dumps(report, indent=2))
    return 0 if report['status'] == 'passed' else 1



def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument('--directory', type=Path)
    source.add_argument('--synthetic-fixture', action='store_true',
        help='Run real PowerShell transport checks using sealed synthetic files; no Godot execution')
    parser.add_argument('--profile', choices=('compat','threaded'), default='compat',
        help='Profile for --synthetic-fixture only')
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if os.name != 'nt':
        parser.error('This qualification requires actual Windows PowerShell')
    output = args.output.resolve()
    output.parent.mkdir(parents=True,exist_ok=True)
    if args.synthetic_fixture:
        with tempfile.TemporaryDirectory(prefix='web-preview-synthetic-',dir=output.parent) as temporary:
            directory = create_synthetic_evaluator(Path(temporary),args.profile)
            return run_preview(directory,output,synthetic=True)
    return run_preview(args.directory.resolve(),output)


if __name__ == '__main__':
    raise SystemExit(main())
