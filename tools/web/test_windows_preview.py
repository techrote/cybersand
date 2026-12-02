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


def windows_process_identity(process_handle: int | None = None) -> dict:
    """Query the actual process token, not inherited environment account names."""
    import ctypes
    from ctypes import wintypes
    advapi = ctypes.WinDLL('advapi32', use_last_error=True)
    kernel = ctypes.WinDLL('kernel32', use_last_error=True)
    handle_p = ctypes.POINTER(wintypes.HANDLE)
    dword_p = ctypes.POINTER(wintypes.DWORD)
    advapi.OpenProcessToken.argtypes = [wintypes.HANDLE,wintypes.DWORD,handle_p]
    advapi.OpenProcessToken.restype = wintypes.BOOL
    advapi.GetTokenInformation.argtypes = [wintypes.HANDLE,ctypes.c_int,ctypes.c_void_p,wintypes.DWORD,dword_p]
    advapi.GetTokenInformation.restype = wintypes.BOOL
    advapi.DuplicateToken.argtypes = [wintypes.HANDLE,ctypes.c_int,handle_p]
    advapi.DuplicateToken.restype = wintypes.BOOL
    advapi.CreateWellKnownSid.argtypes = [ctypes.c_int,ctypes.c_void_p,ctypes.c_void_p,dword_p]
    advapi.CreateWellKnownSid.restype = wintypes.BOOL
    advapi.CheckTokenMembership.argtypes = [wintypes.HANDLE,ctypes.c_void_p,ctypes.POINTER(wintypes.BOOL)]
    advapi.CheckTokenMembership.restype = wintypes.BOOL
    advapi.ConvertSidToStringSidW.argtypes = [ctypes.c_void_p,ctypes.POINTER(wintypes.LPWSTR)]
    advapi.ConvertSidToStringSidW.restype = wintypes.BOOL
    kernel.GetCurrentProcess.restype = wintypes.HANDLE
    kernel.CloseHandle.argtypes = [wintypes.HANDLE]
    kernel.CloseHandle.restype = wintypes.BOOL
    kernel.LocalFree.argtypes = [ctypes.c_void_p]
    kernel.LocalFree.restype = ctypes.c_void_p
    def checked(ok):
        if not ok:
            raise ctypes.WinError(ctypes.get_last_error())
    token = wintypes.HANDLE()
    duplicate = wintypes.HANDLE()
    sid_text = wintypes.LPWSTR()
    process = kernel.GetCurrentProcess() if process_handle is None else process_handle
    checked(advapi.OpenProcessToken(process,0x000A,ctypes.byref(token)))
    try:
        needed = wintypes.DWORD()
        advapi.GetTokenInformation(token,1,None,0,ctypes.byref(needed))
        if not 0 < needed.value <= 4096:
            raise RuntimeError('Cannot determine the process token owner')
        owner = ctypes.create_string_buffer(needed.value)
        checked(advapi.GetTokenInformation(token,1,owner,len(owner),ctypes.byref(needed)))
        owner_sid = ctypes.cast(owner,ctypes.POINTER(ctypes.c_void_p)).contents.value
        checked(advapi.ConvertSidToStringSidW(owner_sid,ctypes.byref(sid_text)))
        elevated = wintypes.DWORD()
        checked(advapi.GetTokenInformation(token,20,ctypes.byref(elevated),
            ctypes.sizeof(elevated),ctypes.byref(needed)))
        checked(advapi.DuplicateToken(token,2,ctypes.byref(duplicate)))
        administrator_sid = ctypes.create_string_buffer(68)
        sid_size = wintypes.DWORD(len(administrator_sid))
        checked(advapi.CreateWellKnownSid(26,None,administrator_sid,ctypes.byref(sid_size)))
        member = wintypes.BOOL()
        checked(advapi.CheckTokenMembership(duplicate,administrator_sid,ctypes.byref(member)))
        return {'user_sid':sid_text.value,'token_elevated':bool(elevated.value),
                'administrators_member':bool(member.value),
                'proof':'OpenProcessToken/GetTokenInformation and CheckTokenMembership'}
    finally:
        if sid_text:
            kernel.LocalFree(ctypes.cast(sid_text,ctypes.c_void_p))
        if duplicate:
            kernel.CloseHandle(duplicate)
        kernel.CloseHandle(token)


def require_standard_identity(identity: dict, expected_sid: str | None = None) -> None:
    if identity['token_elevated'] or identity['administrators_member']:
        raise RuntimeError('Standard-user contract was launched with an administrator token')
    if expected_sid is not None and identity['user_sid'] != expected_sid:
        raise RuntimeError('Standard-user contract did not run as its owned temporary account')


def stream_digest(stream) -> tuple[int,str]:
    digest = hashlib.sha256()
    total = 0
    deadline = time.monotonic()+45
    while chunk := stream.read(1024*1024):
        total += len(chunk)
        digest.update(chunk)
        if time.monotonic() > deadline:
            raise RuntimeError('Static payload transfer exceeded its bounded client interval')
    return total,digest.hexdigest()


def raw_http(port: int, request: bytes) -> tuple[int,dict[str,str],bytes]:
    """Observe wire bytes, including an incorrectly emitted HEAD body."""
    received = bytearray()
    with socket.create_connection(('127.0.0.1',port),timeout=10) as client:
        client.settimeout(10)
        client.sendall(request)
        while True:
            try:
                chunk = client.recv(4096)
            except ConnectionResetError:
                if not received:
                    raise
                break
            if not chunk:
                break
            received.extend(chunk)
            if len(received) > 65536:
                raise RuntimeError('Small HTTP control returned unbounded bytes')
    header,separator,body = bytes(received).partition(b'\r\n\r\n')
    if not separator:
        raise RuntimeError('Preview omitted the complete HTTP header')
    lines = header.decode('ascii').split('\r\n')
    status = int(lines[0].split(' ',2)[1])
    headers = {name.lower():value.strip() for name,value in
               (line.split(':',1) for line in lines[1:])}
    return status,headers,body


def qualify_streaming(directory: Path, url: str, port: int, checks: list[dict]) -> None:
    for name,mime in [('index.wasm','application/wasm'),('index.pck','application/octet-stream')]:
        with (directory/name).open('rb') as local:
            expected_size,expected_sha = stream_digest(local)
        started = time.monotonic()
        with urllib.request.urlopen(url+name,timeout=10) as response:
            declared = int(response.headers['Content-Length'])
            if response.headers.get_content_type() != mime:
                raise RuntimeError('Streamed payload MIME differs: '+name)
            size,sha = stream_digest(response)
        if size != expected_size or declared != expected_size or sha != expected_sha:
            raise RuntimeError('Streamed payload is incomplete or changed: '+name)
        checks.append({'name':'actual-powershell-complete-streamed-'+Path(name).suffix[1:],
            'ok':True,'bytes':size,'sha256':sha,'elapsed_ms':(time.monotonic()-started)*1000,
            'client_read_chunk_bytes':1024*1024})
    host = f'Host: localhost:{port}\r\nConnection: close\r\n'
    status,headers,body = raw_http(port,('HEAD /index.wasm HTTP/1.1\r\n'+host+'\r\n').encode('ascii'))
    if status != 200 or body or int(headers.get('content-length','-1')) != (directory/'index.wasm').stat().st_size:
        raise RuntimeError('HEAD emitted a body or failed to declare the full WASM length')
    checks.append({'name':'actual-powershell-head-has-no-wire-body','ok':True,
        'body_bytes':len(body),'content_length':int(headers['content-length'])})
    status,headers,body = raw_http(port,('POST /index.html HTTP/1.1\r\n'+host+'Content-Length: 0\r\n\r\n').encode('ascii'))
    if status != 405 or headers.get('allow') != 'GET, HEAD':
        raise RuntimeError('Unsupported method was not explicitly refused')
    checks.append({'name':'actual-powershell-unsupported-method-refused','ok':True,'http_status':status})
    status,headers,body = raw_http(port,b'GET /index.html HTTP/1.1\r\nHost: outside.invalid\r\n\r\n')
    if status != 403:
        raise RuntimeError('A non-loopback Host was accepted')
    checks.append({'name':'actual-powershell-unrelated-host-refused','ok':True,'http_status':status})
    # A browser's speculative idle connection must not occupy the only serving loop.
    with socket.create_connection(('127.0.0.1',port),timeout=2):
        with urllib.request.urlopen(f'http://127.0.0.1:{port}/',timeout=2) as response:
            if response.read() != (directory/'index.html').read_bytes():
                raise RuntimeError('Idle connection interfered with an ordinary file request')
    checks.append({'name':'actual-powershell-idle-connection-does-not-block-files','ok':True})
    oversized = ('GET / HTTP/1.1\r\n'+host+'X-Owned-Header: '+'a'*17000+'\r\n\r\n').encode('ascii')
    status,headers,body = raw_http(port,oversized)
    expected_refusal = b'Request Header Fields Too Large\n'
    if status != 431 or body != expected_refusal or int(headers.get('content-length','-1')) != len(body):
        raise RuntimeError('Oversized request headers lacked the complete bounded 431 refusal')
    checks.append({'name':'actual-powershell-header-limit-refused','ok':True,'http_status':status,
        'request_bytes':len(oversized),'body_bytes':len(body),
        'body_sha256':hashlib.sha256(body).hexdigest(),'content_length':int(headers['content-length'])})
    with urllib.request.urlopen(url,timeout=2) as response:
        if response.read() != (directory/'index.html').read_bytes():
            raise RuntimeError('Header-limit refusal interfered with the following ordinary request')
    checks.append({'name':'actual-powershell-file-served-after-header-refusal','ok':True})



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
                except urllib.error.HTTPError as response:
                    raise RuntimeError('Damaged evaluator served HTTP '+str(response.code)+': '+label) from response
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
        # Several server write chunks, still synthetic transport bytes without Godot execution.
        for name in ('index.wasm','index.pck'):
            (fixture.export/name).write_bytes(('owned-synthetic-transport:'+name+'\n').encode()+bytes(range(256))*513)
        fixture.seal()
        destination.mkdir(parents=True,exist_ok=True)
        archive = destination/'synthetic-evaluator.zip'
        package(fixture.export,archive)
        with zipfile.ZipFile(archive) as source_zip:
            source_zip.extractall(destination)
        return destination/('CyberSand-Web-'+profile)
    finally:
        fixture.tearDown()


def qualify_ux_launch(directory: Path, output: Path, checks: list[dict],
                      require_standard_user: bool, expected_user_sid: str | None) -> None:
    """Exercise the explicit launch switch after the ordinary transport controls."""
    port = reserve_port()
    url = f'http://localhost:{port}/?web_ux=1'
    command = [shutil.which('powershell.exe') or 'powershell.exe', '-NoProfile',
               '-ExecutionPolicy', 'Bypass', '-File', str(directory/'Start-WebPreview.ps1'),
               '-Port', str(port), '-NoOpen', '-UXLab']
    log_path = output.with_name(output.stem+'-ux-launch.log')
    child = None
    process_identity = None
    try:
        with log_path.open('w', encoding='utf-8') as log:
            child = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT)
            process_identity = windows_process_identity(int(child._handle))
            if require_standard_user:
                require_standard_identity(process_identity, expected_user_sid)
            until = time.monotonic()+45
            response = None
            while time.monotonic() < until and child.poll() is None:
                try:
                    response = urllib.request.urlopen(url, timeout=2)
                    break
                except (OSError, urllib.error.URLError):
                    time.sleep(.2)
            if response is None:
                raise RuntimeError('Explicit UX preview did not start; its original PowerShell output is retained')
            with response:
                if response.read() != (directory/'index.html').read_bytes():
                    raise RuntimeError('Explicit UX preview returned different HTML bytes')
                for name, expected in [('Cross-Origin-Opener-Policy','same-origin'),
                                       ('Cross-Origin-Embedder-Policy','require-corp'),
                                       ('Cross-Origin-Resource-Policy','same-origin'),
                                       ('Cache-Control','no-store')]:
                    if response.headers.get(name) != expected:
                        raise RuntimeError('Explicit UX preview lost header '+name)
            wanted = 'Experimental UX laboratory (Draft/HOLD): '+url
            while wanted not in log_path.read_text(encoding='utf-8',errors='replace') and time.monotonic()<until:
                if child.poll() is not None:
                    break
                time.sleep(.02)
            if wanted not in log_path.read_text(encoding='utf-8',errors='replace'):
                raise RuntimeError('Explicit UX preview did not report the unchanged origin and requested query')
        checks.append({'name':'actual-powershell-explicit-ux-launch-url-and-bytes','ok':True,
                       'command':command,'launch_url':url,'process_identity':process_identity,
                       'html_sha256':hashlib.sha256((directory/'index.html').read_bytes()).hexdigest(),
                       'scope':'No browser was opened; verifies launch selection and HTTP delivery, not LAB execution.'})
    finally:
        if child is not None and child.poll() is None:
            child.terminate()
            child.wait(timeout=10)


def run_preview(directory: Path, output: Path, synthetic: bool = False,
                require_standard_user: bool = False, expected_user_sid: str | None = None) -> int:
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
        payload = json.loads((directory/'build-info.json').read_text(encoding='utf-8'))
        report['payload_identity'] = {key:payload.get(key) for key in
            ('source_commit','source_tree','profile','application_inputs_sha256','has_local_changes')}
        report['payload_identity']['native_sha256'] = payload.get('water_runtime',{}).get('sha256')
        report['launcher_sha256'] = hashlib.sha256((directory/'Start-WebPreview.ps1').read_bytes()).hexdigest()
        harness_identity = windows_process_identity()
        report['process_identities'] = {'harness':harness_identity}
        report['standard_user_required'] = require_standard_user
        if require_standard_user:
            require_standard_identity(harness_identity,expected_user_sid)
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
            preview_identity = windows_process_identity(int(child._handle))
            report['process_identities']['preview'] = preview_identity
            if require_standard_user:
                require_standard_identity(preview_identity,expected_user_sid or harness_identity['user_sid'])
                report['checks'].append({'name':'actual-powershell-standard-user-token','ok':True,
                    'harness':harness_identity,'preview':preview_identity})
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
            lab = payload.get('browser_shell', {}).get('ux_lab')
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
            qualify_streaming(directory,url,port,report['checks'])
            # Preserve earlier positive checks if a later control fails.
            qualify_package_refusals(directory,output,report['checks'])
            if lab:
                qualify_ux_launch(directory,output,report['checks'],require_standard_user,
                                  expected_user_sid or harness_identity['user_sid'])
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
    source.add_argument('--directory',type=Path)
    source.add_argument('--synthetic-fixture',action='store_true',
        help='Run PowerShell transport checks with sealed synthetic files; no Godot execution')
    source.add_argument('--prepare-synthetic-fixture',type=Path,
        help='Only package the maintained synthetic fixture for a separate standard-user process')
    parser.add_argument('--prepared-synthetic',action='store_true',
        help='The supplied --directory is a synthetic fixture, not a Godot evaluator')
    parser.add_argument('--profile',choices=('compat','threaded'),default='compat')
    parser.add_argument('--require-standard-user',action='store_true')
    parser.add_argument('--expected-user-sid',
        help='Require the harness and preview tokens to belong to this owned test account')
    parser.add_argument('--output',type=Path,required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    output.parent.mkdir(parents=True,exist_ok=True)
    if args.prepared_synthetic and args.directory is None:
        parser.error('--prepared-synthetic requires --directory')
    if args.expected_user_sid and not args.require_standard_user:
        parser.error('--expected-user-sid requires --require-standard-user')
    if args.prepare_synthetic_fixture is not None:
        directory = create_synthetic_evaluator(args.prepare_synthetic_fixture.resolve(),args.profile)
        prepared = {'schema':'cybersand-web-preview-fixture-preparation-v1','status':'prepared',
            'directory':str(directory),'profile':args.profile,
            'scope':'Sealed synthetic transport/identity fixture only; no server or Godot execution.'}
        output.write_text(json.dumps(prepared,indent=2)+'\n',encoding='utf-8')
        print(json.dumps(prepared,indent=2))
        return 0
    if os.name != 'nt':
        parser.error('This qualification requires actual Windows PowerShell')
    options = {'require_standard_user':args.require_standard_user,'expected_user_sid':args.expected_user_sid}
    if args.synthetic_fixture:
        with tempfile.TemporaryDirectory(prefix='web-preview-synthetic-',dir=output.parent) as temporary:
            directory = create_synthetic_evaluator(Path(temporary),args.profile)
            return run_preview(directory,output,synthetic=True,**options)
    return run_preview(args.directory.resolve(),output,synthetic=args.prepared_synthetic,**options)


if __name__ == '__main__':
    raise SystemExit(main())
