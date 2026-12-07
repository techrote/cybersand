"""Supplemental exact-K hosted FXC calibration; default invocation is inert.

Default execution retains two System32 calls. Explicit --compare-sdk makes one
System32/SDK/SDK/System32 comparison, requiring the already installed SDK Redist
bytes. No Godot, GPU, dependency installation or shipped compiler pin changes.
"""
from __future__ import annotations
import argparse
import contextlib
import ctypes
import datetime as dt
import gzip
import hashlib
import io
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time
import zipfile

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
SOURCE = 'f48f890ed729fc280094c6e318bb9cda239e2142'
TREE = 'c0bf426660a3f42c82275b1ccc7f4233bdc58888'
ARTIFACT = 16046908232
PRODUCER = 47787045760
ARCHIVE_BYTES = 4187972
ARCHIVE_SHA = 'ec387b5671900264fa9b2ca5bbdb867fa4282ca0b3673b48563ec10230f312f6'
CACHE_SHA = 'ed95eac287082801c69cbb03782fd5c4b1fa3acaf4e1f8c34e2050c978734a81'
EXPANDED_SHA = 'ac8c9ca1f257c0525871c8eaf9f1cdc8ff89afbfee8fb6efadf5f221abf811b2'
HLSL_SHA = '6d88b1d8b049d3f336435e68dead2edccfc5d61e85899cbf2b8387f824c51fbf'
PIXEL_SHA = 'ba5fc1af77b824e9e5273132f38803121a87402679e36c356fc584dd84ebac38'
PROBE_SHA = 'd785b7b6a9d271dfa7956517ec18cff11804c244052e377e24d529a37fcdea23'
SDK_SHA = '1da540a0ddbc54de4142570c8ec4a4566ef610fce72c181efb55a9332c480790'
SDK_BYTES = 4741544
SDK_VERSION = '10.0.26100.9457'
COMPARISON_ORDER = ('system', 'sdk', 'sdk', 'system')
PREFIX = 'review/execution/cumulative-workbench-user/Roaming/Godot/app_userdata/Cyber Sand Reference Sandbox/shader_cache/EGL/'
PROFILE_KEYS = ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP', 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME')


def require(condition, message):
    if not condition: raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def sha(path):
    with Path(path).open('rb') as stream: return hashlib.file_digest(stream, 'sha256').hexdigest()


def save(path, data):
    Path(path).write_text(json.dumps(data, indent=2, allow_nan=False)+'\n', encoding='utf-8')


def pairs(items):
    result = {}
    for key, value in items:
        require(key not in result, 'Duplicate JSON member')
        result[key] = value
    return result


def decode(raw):
    return json.loads(raw, object_pairs_hook=pairs,
                      parse_constant=lambda v: (_ for _ in ()).throw(ValueError('Nonfinite JSON')))


def authenticate(metadata, archive):
    """API and whole ZIP identity precede CRC and selection of one owned cache."""
    run = metadata.get('workflow_run', {})
    require(type(metadata.get('id')) is int and metadata['id'] == ARTIFACT
            and metadata.get('name') == 'rapier-production-independent-archive-review-47787045760-1'
            and metadata.get('size_in_bytes') == ARCHIVE_BYTES
            and metadata.get('digest') == 'sha256:'+ARCHIVE_SHA
            and run.get('id') == PRODUCER and run.get('head_sha') == SOURCE,
            'Original artifact API identity differs')
    require(len(archive) == ARCHIVE_BYTES and digest(archive) == ARCHIVE_SHA, 'Original artifact bytes differ')
    with zipfile.ZipFile(io.BytesIO(archive)) as bundle:
        items = bundle.infolist()
        require(len(items) <= 1000 and sum(i.file_size for i in items) <= 64*1024*1024, 'ZIP bound exceeded')
        require(len({i.filename.casefold() for i in items}) == len(items), 'Duplicate ZIP member')
        require(bundle.testzip() is None, 'ZIP CRC failed')
        matches = []
        for item in items:
            if item.filename.startswith(PREFIX) and item.filename.endswith('.cache') and item.file_size == 124961:
                data = bundle.read(item)
                if digest(data) == CACHE_SHA: matches.append((item.filename, data))
        require(len(matches) == 1, 'Exact authenticated functional palette cache missing/ambiguous')
    member, compressed = matches[0]
    with gzip.GzipFile(fileobj=io.BytesIO(compressed)) as stream: expanded = stream.read(818943)
    require(len(expanded) == 818942 and digest(expanded) == EXPANDED_SHA, 'Expanded retained cache differs')
    # Fixed byte ranges independently authenticated by the sealed program
    # readback. No scanning/importing of unrelated profile or engine contents.
    hlsl = expanded[17035:17035+205071]
    pixel = expanded[227854:227854+589072]
    require(digest(hlsl) == HLSL_SHA and digest(pixel) == PIXEL_SHA, 'Exact HLSL/pixel payload differs')
    require(hlsl.count(b'@@ PIXEL OUTPUT @@') == 1 and pixel[:4] == b'DXBC', 'Retained shader layout differs')
    return hlsl, pixel, {'artifact_id': ARTIFACT, 'producer_run': PRODUCER, 'source_commit': SOURCE,
        'source_tree': TREE, 'archive_bytes': len(archive), 'archive_sha256': digest(archive),
        'api_canonical_json_sha256': digest(json.dumps(metadata, sort_keys=True).encode()), 'zip_crc_checked': True,
        'cache_member': member, 'cache_sha256': CACHE_SHA, 'expanded_sha256': EXPANDED_SHA,
        'hlsl_sha256': HLSL_SHA, 'pixel_sha256': PIXEL_SHA,
        'scope': 'Hosted functional witness; ordinary CMD cache absent; no loaded Godot compiler proof'}


def clean_environment(base, folder, *, auth=False):
    require(not folder.exists(), 'Child profile must be new')
    env = {k: v for k, v in base.items() if not k.upper().startswith(('GIT_', 'CYBERSAND_', 'GODOT_', 'MEGAFLORA_', 'ARCHITECTURE_'))
           and k.upper() not in ('CL', '_CL_', 'LINK', '_LINK_', 'INCLUDE', 'LIB', 'LIBPATH')
           and (auth or k.upper() not in ('GH_TOKEN', 'GITHUB_TOKEN', 'ACTIONS_RUNTIME_TOKEN'))}
    for key in PROFILE_KEYS:
        path = folder/key; path.mkdir(parents=True); env[key] = str(path)
    env.update(PYTHONDONTWRITEBYTECODE='1', PYTHONUTF8='1', PYTHONIOENCODING='utf-8')
    return env


class Children:
    def __init__(self, root): self.root = root; self.count = 0; self.rows = []
    def stop_owned_tree(self, process):
        """Existing Windows taskkill /PID /T pattern; only our held Popen PID."""
        self.count += 1
        label = self.count
        cleanup = {'child': label, 'program': 'taskkill.exe', 'root_pid': process.pid,
                   'tree_requested': True, 'root_joined': False, 'errors': []}
        # The PID may already have been released after wait() timed out. Never
        # send that numeric PID to taskkill once the held process has exited.
        if process.poll() is not None:
            process.wait(timeout=0)
            cleanup.update(tree_requested=False, root_joined=True,
                           root_exited_before_tree_request=True,
                           descendant_cleanup_unresolved=True, tree_cleanup_confirmed=False)
            self.rows.append(cleanup)
            return cleanup
        env = clean_environment(os.environ, self.root/'profiles'/str(label))
        try:
            command = [str(system_directory()/'taskkill.exe'), '/PID', str(process.pid), '/T', '/F']
            killer = subprocess.Popen(command, env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            try: cleanup['tree_returncode'] = killer.wait(timeout=10)
            except subprocess.TimeoutExpired:
                killer.kill()
                try: killer.wait(timeout=2)
                except subprocess.TimeoutExpired: cleanup['errors'].append('taskkill did not join')
        except Exception as error: cleanup['errors'].append(type(error).__name__)
        try:
            if process.poll() is None: process.kill()
            process.wait(timeout=10)
            cleanup['root_joined'] = True
        except Exception as error: cleanup['errors'].append(type(error).__name__)
        cleanup['tree_cleanup_confirmed'] = (cleanup.get('tree_returncode') == 0
                                             and cleanup['root_joined'] and not cleanup['errors'])
        self.rows.append(cleanup)
        return cleanup
    def run(self, command, *, timeout, cwd=None, auth=False, output=None, additions=None, check=True):
        self.count += 1
        label = self.count
        env = clean_environment(os.environ, self.root/'profiles'/str(label), auth=auth)
        env.update(additions or {})
        before = time.monotonic(); process = None; timed_out = False; cleanup = None
        try:
            # File-backed streams cannot hang communicate() on inherited pipes.
            with contextlib.ExitStack() as files:
                stdout = files.enter_context(Path(output).open('xb') if output is not None
                    else tempfile.TemporaryFile(dir=env['TEMP']))
                stderr = files.enter_context(tempfile.TemporaryFile(dir=env['TEMP']))
                process = subprocess.Popen(command, cwd=cwd, env=env, stdout=stdout, stderr=stderr,
                    creationflags=subprocess.CREATE_NEW_PROCESS_GROUP if sys.platform=='win32' else 0)
                try: code = process.wait(timeout=timeout)
                except subprocess.TimeoutExpired:
                    timed_out = True
                    try: cleanup = self.stop_owned_tree(process)
                    except Exception as error: cleanup = {'error_type': type(error).__name__}
                    raise  # Never replace the primary timeout or start another trial.
                stdout.seek(0);stderr.seek(0)
                out = stdout.read(1024*1024+1) if output is None else None
                err = stderr.read(1024*1024+1)
                require(out is None or len(out)<=1024*1024, 'Owned child stdout bound exceeded')
                require(len(err)<=1024*1024, 'Owned child stderr bound exceeded')
                child = subprocess.CompletedProcess(command, code, out, err)
            if check: require(child.returncode == 0, 'Owned child failed (exit '+str(child.returncode)+')')
            return child
        finally:
            self.rows.append({'child': label, 'program': Path(command[0]).name,
                              'timeout_seconds': timeout, 'wall_seconds': time.monotonic()-before,
                              'pid': process.pid if process is not None else None,
                              'timed_out': timed_out, 'cleanup': cleanup, 'seven_fresh_variables': True})


def system_directory():
    buffer = ctypes.create_unicode_buffer(32768)
    kernel = ctypes.windll.kernel32
    kernel.GetSystemDirectoryW.argtypes = [ctypes.c_wchar_p, ctypes.c_uint]
    kernel.GetSystemDirectoryW.restype = ctypes.c_uint
    n = kernel.GetSystemDirectoryW(buffer, len(buffer))
    require(0 < n < len(buffer), 'System directory unavailable')
    return Path(buffer.value)


def compiler_metadata(path=None):
    """Windows metadata APIs only; no DLL compilation or device operation."""
    path = system_directory()/'d3dcompiler_47.dll' if path is None else Path(path).absolute()
    require(path.is_file() and not path.is_symlink() and path.resolve()==path.absolute(), 'Compiler unavailable/aliased')
    ignored = ctypes.c_ulong()
    version = ctypes.windll.version
    version.GetFileVersionInfoSizeW.argtypes = [ctypes.c_wchar_p, ctypes.POINTER(ctypes.c_ulong)]
    version.GetFileVersionInfoSizeW.restype = ctypes.c_ulong
    version.GetFileVersionInfoW.argtypes = [ctypes.c_wchar_p, ctypes.c_ulong, ctypes.c_ulong, ctypes.c_void_p]
    version.GetFileVersionInfoW.restype = ctypes.c_int
    version.VerQueryValueW.argtypes = [ctypes.c_void_p, ctypes.c_wchar_p, ctypes.POINTER(ctypes.c_void_p), ctypes.POINTER(ctypes.c_uint)]
    version.VerQueryValueW.restype = ctypes.c_int
    size = version.GetFileVersionInfoSizeW(str(path), ctypes.byref(ignored))
    require(size > 0, 'Compiler version unavailable')
    data = ctypes.create_string_buffer(size)
    require(version.GetFileVersionInfoW(str(path), 0, size, data), 'Compiler version read failed')
    pointer = ctypes.c_void_p(); count = ctypes.c_uint()
    require(version.VerQueryValueW(data, '\\', ctypes.byref(pointer), ctypes.byref(count)), 'Compiler version query failed')
    values = ctypes.cast(pointer, ctypes.POINTER(ctypes.c_uint32))
    require(count.value >= 52 and values[0] == 0xFEEF04BD, 'Compiler fixed version malformed')
    v = [values[2] >> 16, values[2] & 65535, values[3] >> 16, values[3] & 65535]
    return {'path': str(path.resolve()), 'sha256': sha(path), 'bytes': path.stat().st_size,
            'file_version': '.'.join(map(str, v))}


def sdk_compiler_path():
    return Path(os.environ['ProgramFiles(x86)'])/'Windows Kits/10/Redist/D3D/x64/d3dcompiler_47.dll'


def validate_sdk_compiler(info):
    """Validate observed installed metadata; never download, copy or load a DLL."""
    require(info['sha256']==SDK_SHA and info['bytes']==SDK_BYTES and info['file_version']==SDK_VERSION,
            'Expected installed SDK Redist compiler absent/different; no fallback')
    require(Path(info['path']).resolve()==sdk_compiler_path().resolve(), 'SDK Redist path differs')


SDK_SIGNATURE_COMMAND = r"""$ErrorActionPreference = 'Stop'
try {
$s = Microsoft.PowerShell.Security\Get-AuthenticodeSignature -LiteralPath $env:ADMISSION003_SDK_COMPILER_PATH
$subject = $null; $thumbprint = $null
if ($null -ne $s.SignerCertificate) {
    $subject = [string]$s.SignerCertificate.Subject
    $thumbprint = [string]$s.SignerCertificate.Thumbprint
}
[pscustomobject]@{status=[string]$s.Status;subject=$subject;thumbprint=$thumbprint;signature_type=[string]$s.SignatureType} | Microsoft.PowerShell.Utility\ConvertTo-Json -Compress
} catch {
    $caught = $_
    $errorType = [string]$caught.Exception.GetType().FullName
    $errorId = [string]$caught.FullyQualifiedErrorId
    if ($errorType -notmatch '^[A-Za-z0-9_.-]{1,256}$') { $errorType = 'unexported' }
    if ($errorId -notmatch '^[A-Za-z0-9_.,-]{1,256}$') { $errorId = 'unexported' }
    $code = $caught.Exception.HResult.ToString([System.Globalization.CultureInfo]::InvariantCulture)
    [Console]::Out.WriteLine('{"query_error":{"exception_type":"' + $errorType + '","fully_qualified_error_id":"' + $errorId + '","hresult":' + $code + '}}')
    exit 1
}
"""


def observe_sdk_signature(children, path):
    # Standard file trust metadata only. PKI/revocation/cache activity is possible;
    # this is not a claim of network-free execution or production licensing.
    path = Path(path)
    require(path.resolve()==sdk_compiler_path().resolve() and sha(path)==SDK_SHA,
            'SDK bytes/path changed before signature query')
    powershell = system_directory()/'WindowsPowerShell/v1.0/powershell.exe'
    modules = powershell.parent/'Modules'
    require(modules.is_dir() and not modules.is_symlink() and modules.resolve()==modules.absolute(),
            'System PowerShell module directory unavailable/aliased')
    reply = children.run([str(powershell), '-NoLogo', '-NoProfile', '-NonInteractive',
                          '-Command', SDK_SIGNATURE_COMMAND], timeout=30,
                         additions={'ADMISSION003_SDK_COMPILER_PATH': str(path),
                                    'PSModulePath': str(modules)}, check=False)
    if reply.returncode != 0:
        # Retain only bounded machine identifiers. Messages, raw service streams,
        # stack traces and paths remain private; failure never grants trust.
        failure = {'query_failed': True, 'returncode': reply.returncode,
                   'stdout_bytes': len(reply.stdout), 'stdout_sha256': digest(reply.stdout),
                   'stderr_bytes': len(reply.stderr), 'stderr_sha256': digest(reply.stderr)}
        try:
            info = decode(reply.stdout) if len(reply.stdout) <= 16384 else None
            error = info['query_error'] if type(info) is dict and set(info)=={'query_error'} else None
            require(type(error) is dict and set(error)=={'exception_type','fully_qualified_error_id','hresult'}
                    and type(error['exception_type']) is str
                    and re.fullmatch('[A-Za-z0-9_.-]{1,256}',error['exception_type'])
                    and type(error['fully_qualified_error_id']) is str
                    and re.fullmatch('[A-Za-z0-9_.,-]{1,256}',error['fully_qualified_error_id'])
                    and type(error['hresult']) is int and -(2**31) <= error['hresult'] < 2**31,
                    'Unexportable signature-query diagnostic')
            failure['error'] = error
        except (ValueError, TypeError, KeyError):
            failure['structured_error_unavailable'] = True
        return failure
    require(len(reply.stdout)<=16384, 'Signature metadata bound exceeded')
    info = decode(reply.stdout)
    require(type(info) is dict and set(info)=={'status','subject','thumbprint','signature_type'}
            and all(value is None or (type(value) is str and len(value)<=1024) for value in info.values()),
            'Signature metadata layout differs')
    return info


def validate_sdk_signature(info):
    require(not info.get('query_failed'), 'SDK signature query failed; trust verdict unknown')
    attributes = {part.strip() for part in (info.get('subject') or '').split(',')}
    organizations = {part for part in attributes if part.startswith('O=')}
    common_names = {part for part in attributes if part.startswith('CN=')}
    require(info.get('status')=='Valid' and organizations=={'O=Microsoft Corporation'}
            and len(common_names)==1 and common_names <= {'CN=Microsoft Windows','CN=Microsoft Corporation'}
            and type(info.get('thumbprint')) is str and re.fullmatch('[0-9A-Fa-f]{40}',info['thumbprint'])
            and info.get('signature_type') in ('Authenticode','Catalog'),
            'SDK signature is not a valid Microsoft signature')


def build_probe(children, output):
    """Use installed MSVC/SDK only; no environment helper or installer."""
    vswhere = Path(os.environ['ProgramFiles(x86)'])/'Microsoft Visual Studio/Installer/vswhere.exe'
    result = children.run([str(vswhere), '-latest', '-products', '*', '-requires',
        'Microsoft.VisualStudio.Component.VC.Tools.x86.x64', '-property', 'installationPath'], timeout=60)
    vs = Path(result.stdout.decode('utf-8-sig').strip())
    version = (vs/'VC/Auxiliary/Build/Microsoft.VCToolsVersion.default.txt').read_text(encoding='utf-8-sig').strip()
    require(re.fullmatch(r'[0-9.]+', version), 'Installed MSVC version malformed')
    vc = vs/'VC/Tools/MSVC'/version
    sdk = Path(os.environ['ProgramFiles(x86)'])/'Windows Kits/10'
    available = [p for p in (sdk/'Include').iterdir() if re.fullmatch(r'\d+\.\d+\.\d+\.\d+', p.name)
                 and all((p/q).is_dir() for q in ('ucrt', 'um', 'shared'))]
    require(available, 'Installed Windows SDK unavailable')
    include = max(available, key=lambda p: tuple(map(int, p.name.split('.'))))
    cl = vc/'bin/Hostx64/x64/cl.exe'; require(cl.is_file(), 'Installed x64 MSVC unavailable')
    exe = output/'probe.exe'
    vc_bin = vc/'bin/Hostx64/x64'; sdk_bin = sdk/'bin'/include.name/'x64'
    link = vc_bin/'link.exe'; mt = sdk_bin/'mt.exe'
    require(link.is_file() and mt.is_file(), 'Chosen installed link/manifest tools unavailable')
    env = {'PATH': str(vc_bin)+';'+str(sdk_bin)+';'+os.environ.get('PATH',''),
           'INCLUDE': ';'.join(map(str, [vc/'include', include/'ucrt', include/'um', include/'shared'])),
           'LIB': ';'.join(map(str, [vc/'lib/x64', sdk/'Lib'/include.name/'ucrt/x64', sdk/'Lib'/include.name/'um/x64']))}
    command = [str(cl), '/nologo', '/std:c++17', '/EHsc', '/W4', '/O2', '/MT', '/D_WIN32_WINNT=0x0A00',
               str(HERE/'probe.cpp'), '/Fe:'+str(exe), '/Fo:'+str(output/'probe.obj'),
               '/link', 'kernel32.lib', 'dxguid.lib', 'powrprof.lib', 'psapi.lib']
    proof = {'cl_path': str(cl), 'cl_sha256': sha(cl), 'msvc_tools_version': version,
             'link_path': str(link), 'link_sha256': sha(link), 'mt_path': str(mt), 'mt_sha256': sha(mt),
             'path_prefix': [str(vc_bin), str(sdk_bin)],
             'sdk_version': include.name, 'probe_source_sha256': sha(HERE/'probe.cpp'), 'command': command}
    save(output/'public/build-inputs.json', proof)
    result = children.run(command, timeout=120, cwd=output, additions=env, check=False)
    require(len(result.stdout)+len(result.stderr) <= 1024*1024, 'Build log bound exceeded')
    (output/'public/build.log').write_bytes(result.stdout+result.stderr)
    require(result.returncode == 0, 'Installed MSVC build failed')
    return exe, dict(proof, probe_sha256=sha(exe))


def validate_trial(raw, binary, compiler):
    require(len(raw) <= 1024*1024, 'Probe log bound exceeded')
    rows = [decode(line) for line in raw.splitlines()]
    require(len(rows) <= 64 and all(isinstance(r, dict) for r in rows), 'Probe JSON layout differs')
    config = [r for r in rows if r.get('event') == 'compiler_configuration']
    phases = [r for r in rows if r.get('event') == 'phase_end']
    results = [r for r in rows if r.get('event') == 'binary_result']
    require(len(config) == len(phases) == len(results) == 1, 'Missing/extra compiler phase')
    c = config[0];p = phases[0]
    require(Path(c.get('module', '')).resolve() == Path(compiler).resolve()
            and type(c.get('flags1_pinned_angle_default')) is int and type(c.get('flags2')) is int
            and c.get('flags1_pinned_angle_default') == 49152 and c.get('flags2') == 0
            and c.get('entry') == 'main' and c.get('target') == 'ps_5_0'
            and c.get('loop_flatten_macro') == '1' and c.get('template_bytes') == 205071,
            'Actual compiler path/flags/input identity differs')
    require(p.get('phase') == 'D3DCompile' and type(p.get('hresult')) is int and p.get('hresult') == 0, 'Compiler API failed')
    for key in ('wall_seconds', 'own_user_seconds', 'own_kernel_seconds'):
        require(type(p.get(key)) in (int, float) and math.isfinite(p[key]) and p[key] >= 0, 'API clock invalid')
    require(results[0].get('actual_retained_dxbc_byte_equal') is True
            and results[0].get('bytes') == len(binary) == 589072 and digest(binary) == PIXEL_SHA,
            'Actual compiled DXBC differs from retained hosted K')
    return {'api': p, 'configuration': c, 'pixel_sha256': digest(binary), 'byte_identity': True}


def compile_trials(children, exe, public, compiler, executable_sha, deadline, results, sdk_compiler=None):
    order = [('system', compiler)]*2 if sdk_compiler is None else [
        (arm, compiler if arm=='system' else sdk_compiler) for arm in COMPARISON_ORDER]
    for index, (arm, actual_compiler) in enumerate(order):
        require((deadline-dt.datetime.now(dt.timezone.utc)).total_seconds() >= (len(order)-index)*180+60,
                'All literal180s children plus retention do not fit')
        require(sha(exe) == executable_sha and sha(HERE/'probe.cpp') == PROBE_SHA
                and sha(public/'input.hlsl') == HLSL_SHA and sha(public/'expected.dxbc') == PIXEL_SHA,
                'Frozen calibration input drift')
        if sdk_compiler is not None:
            require(sha(Path(sdk_compiler))==SDK_SHA, 'Installed SDK Redist changed before trial')
        binary = public/f'compiled-{index+1}.dxbc';log = public/f'compile-{index+1}.jsonl'
        children.run([str(exe), 'compile', str(public/'input.hlsl'), str(public/'expected.dxbc'),
                      str(binary), actual_compiler], timeout=180, output=log)
        result = validate_trial(log.read_bytes(), binary.read_bytes(), actual_compiler)
        if sdk_compiler is not None: result['compiler_arm'] = arm
        results.append(result)


def retain_afterchecks(report, expected):
    """Custody failures downgrade a result; never erase the original failure."""
    report['provenance_after'] = {}
    for name, (path, before) in expected.items():
        row = {'path': str(path), 'before_sha256': before, 'after_sha256': None, 'matched': False}
        report['provenance_after'][name] = row
        try:
            require(path.is_file() and not path.is_symlink() and path.resolve()==path.absolute(), 'Input missing/aliased')
            row['after_sha256'] = sha(path);row['matched'] = row['after_sha256'] == before
        except Exception as error: row['error_type'] = type(error).__name__
        if not row['matched']:
            report['status'] = 'failed';report['errors'].append('After-check failed: '+name)
    if 'compiler_before' in report:
        try:
            report['compiler_after'] = compiler_metadata()
            require(report['compiler_after']==report['compiler_before'], 'System compiler changed')
        except Exception as error:
            report['status']='failed';report['errors'].append('Compiler after-check: '+type(error).__name__)
    if 'sdk_compiler_before' in report:
        try:
            report['sdk_compiler_after'] = compiler_metadata(report['sdk_compiler_before']['path'])
            require(report['sdk_compiler_after']==report['sdk_compiler_before'], 'SDK compiler changed')
        except Exception as error:
            report['status']='failed';report['errors'].append('SDK compiler after-check: '+type(error).__name__)
    report['helper_sha256_after'] = report['provenance_after'].get('helper',{}).get('after_sha256')


def execute(output, deadline, compare_sdk=False):
    require(sys.platform == 'win32' and os.environ.get('GITHUB_ACTIONS') == 'true', 'Hosted Windows execution required')
    require(re.fullmatch(r'[1-9][0-9]*', os.environ.get('GITHUB_RUN_ID', '')), 'Actual run identity missing')
    output = output.absolute();temporary = Path(os.environ['RUNNER_TEMP']).resolve()
    require(output.resolve() == output and output.is_relative_to(temporary) and output != temporary
            and not output.exists() and not output.is_relative_to(REPO), 'Output must be new and owned RUNNER_TEMP data')
    require(deadline.tzinfo is not None and (900 if compare_sdk else 540) <= (deadline-dt.datetime.now(dt.timezone.utc)).total_seconds() <= 1200,
            'Full child ceilings plus retention do not fit')
    output.mkdir(parents=True);public = output/'public';public.mkdir();children = Children(output)
    report = {'schema': 'cybersand.hosted-fxc-sdk-comparison.v1' if compare_sdk else 'cybersand.hosted-fxc-calibration.v1',
              'status': 'failed', 'trials': [], 'errors': [],
              'source_commit': SOURCE, 'source_tree': TREE, 'run_id': os.environ['GITHUB_RUN_ID'],
              'application_admission_credit': False, 'whole_Main_causation_proven': False,
              'loaded_Godot_compiler_proven': False, 'ordinary_program_identity_proven': False,
              'owner_platform_comparison_matched': False, 'disposition': 'Experimental / Draft / HOLD'}
    expected = {}
    try:
        report['apparatus_commit'] = os.environ.get('GITHUB_SHA')
        report['helper_sha256_before'] = sha(Path(__file__))
        expected.update(helper=(Path(__file__).absolute(),report['helper_sha256_before']),
                        probe=(HERE/'probe.cpp',PROBE_SHA))
        require(re.fullmatch('[0-9a-f]{40}', report['apparatus_commit'] or ''), 'Actual apparatus SHA missing')
        require(sha(HERE/'probe.cpp') == PROBE_SHA, 'Reviewed compile-only probe drift')
        if compare_sdk:
            report['comparison_order'] = list(COMPARISON_ORDER)
            report['expected_sdk_compiler'] = {'path': str(sdk_compiler_path().absolute()),
                'sha256': SDK_SHA, 'bytes': SDK_BYTES, 'file_version': SDK_VERSION}
            report['sdk_compiler_before'] = compiler_metadata(sdk_compiler_path())
            validate_sdk_compiler(report['sdk_compiler_before'])
            expected['sdk_compiler'] = (Path(report['sdk_compiler_before']['path']), SDK_SHA)
            report['sdk_signature'] = observe_sdk_signature(children, report['sdk_compiler_before']['path'])
            save(public/'sdk-signature.json', report['sdk_signature'])
            validate_sdk_signature(report['sdk_signature'])
            report['compiler_before'] = compiler_metadata()
            report['sdk_preflight_authenticated'] = True
            save(public/'preflight.json', report)  # Failed by default, before network/build/API calls.
        api = output/'artifact-api.json';archive = output/'original-artifact.zip'
        endpoint = 'repos/techrote/cybersand/actions/artifacts/'+str(ARTIFACT)
        for suffix, path in (('', api), ('/zip', archive)):
            children.run(['gh', 'api', endpoint+suffix, '--allow-escape-sequences'], timeout=120, auth=True, output=path)
        require(api.stat().st_size <= 65536, 'API JSON bound exceeded')
        hlsl, pixel, report['input'] = authenticate(decode(api.read_bytes()), archive.read_bytes())
        report['input']['api_raw_sha256'] = sha(api)
        shutil.copyfile(api, public/'artifact-api.json')
        (public/'input.hlsl').write_bytes(hlsl);(public/'expected.dxbc').write_bytes(pixel)
        expected.update(hlsl=(public/'input.hlsl',HLSL_SHA), pixel=(public/'expected.dxbc',PIXEL_SHA))
        shutil.copyfile(HERE/'probe.cpp', public/'probe.cpp')
        if not compare_sdk: report['compiler_before'] = compiler_metadata()
        exe, report['build'] = build_probe(children, output)
        expected['executable'] = (exe,report['build']['probe_sha256'])
        arguments = (children, exe, public, report['compiler_before']['path'],
                     report['build']['probe_sha256'], deadline, report['trials'])
        if compare_sdk: compile_trials(*arguments, sdk_compiler=report['sdk_compiler_before']['path'])
        else: compile_trials(*arguments)
        report['status'] = 'passed'
    except Exception as error:
        report['errors'].append(type(error).__name__+': '+str(error))
    finally:
        retain_afterchecks(report, expected)
        report['children'] = children.rows
        save(public/'result.json', report)
        members = {p.name: {'bytes': p.stat().st_size, 'sha256': sha(p)} for p in public.iterdir() if p.is_file()}
        require(sum(v['bytes'] for v in members.values()) <= 16*1024*1024, 'Public evidence bound exceeded')
        save(public/'manifest.json', members)
    return 0 if report['status'] == 'passed' else 1


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--execute', action='store_true');parser.add_argument('--output', type=Path);parser.add_argument('--deadline-utc')
    parser.add_argument('--compare-sdk', action='store_true', help='One bounded System32/installed SDK/SDK/System32 comparison; no pin')
    args = parser.parse_args(argv)
    if not args.execute:
        print(json.dumps({'status': 'source-plan-only', 'compiler_calls': 0, 'engine_calls': 0, 'network_calls': 0}));return 0
    require(args.output and args.deadline_utc, 'Explicit new output and deadline required')
    return execute(args.output, dt.datetime.fromisoformat(args.deadline_utc.replace('Z', '+00:00')), compare_sdk=args.compare_sdk)


if __name__ == '__main__': raise SystemExit(main())
