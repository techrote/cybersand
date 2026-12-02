#!/usr/bin/env python3
"""Compare a static host with one verified local CyberSand Web payload.

No upload, rewrite, cache installation or runtime substitution is performed.
HTTP/file integrity is structural evidence, separate from browser execution.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import gzip
import hashlib
from html.parser import HTMLParser
import http.client
import json
from pathlib import Path
import sys
import urllib.error
import urllib.parse
import urllib.request

try:
    from .payload_integrity import digest, verify_payload
except ImportError:
    from payload_integrity import digest, verify_payload


MIME_TYPES = {
    '.html': {'text/html'}, '.js': {'text/javascript', 'application/javascript'},
    '.mjs': {'text/javascript', 'application/javascript'}, '.css': {'text/css'},
    '.wasm': {'application/wasm'}, '.pck': {'application/octet-stream'},
    '.json': {'application/json'},
}
ISOLATION = {
    'Cross-Origin-Opener-Policy': 'same-origin',
    'Cross-Origin-Embedder-Policy': 'require-corp',
    'Cross-Origin-Resource-Policy': 'same-origin',
}


class _NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


class _ResponseRefusal(ValueError):
    def __init__(self, code: str, message: str, action: str):
        super().__init__(message)
        self.code = code
        self.action = action


class _CountedResponse:
    """Count the response body before optional gzip decoding, without buffering it."""
    def __init__(self, response):
        self.response = response
        self.bytes = 0

    def read(self, size=-1):
        block = self.response.read(size)
        self.bytes += len(block)
        return block


def _next_step(report: dict, action: str):
    if action not in report['next_steps']:
        report['next_steps'].append(action)


def _progress(report: dict, callback, phase: str, **details):
    report['progress'].update(phase=phase, **details)
    if callback is not None:
        callback(dict(report['progress']))


class _ResourceLinks(HTMLParser):
    """Bounded shell declaration check; not a JavaScript dependency analyzer."""
    def __init__(self):
        super().__init__()
        self.urls: list[str] = []

    def handle_starttag(self, tag, attrs):
        values = dict(attrs)
        if tag in ('script', 'img', 'audio', 'video', 'source', 'iframe', 'embed'):
            if values.get('src'):
                self.urls.append(values['src'])
        if tag == 'object' and values.get('data'):
            self.urls.append(values['data'])
        if tag == 'link' and values.get('href'):
            self.urls.append(values['href'])
        if tag == 'base' and values.get('href'):
            self.urls.append(values['href'])


def deployment_url(value: str) -> str:
    url = urllib.parse.urlsplit(value)
    if url.scheme not in ('http', 'https') or not url.hostname:
        raise ValueError('Deployment needs an HTTP(S) directory URL')
    if url.username is not None or url.password is not None or url.query or url.fragment:
        raise ValueError('Deployment URL must not contain credentials, a query or a fragment')
    host = url.hostname.lower()
    local = host == 'localhost' or host.endswith('.localhost') or host == '::1'
    if host.startswith('127.'):
        parts = host.split('.')
        local = len(parts) == 4 and all(part.isdigit() and 0 <= int(part) <= 255 for part in parts)
    if url.scheme != 'https' and not local:
        raise ValueError('Remote static hosting requires HTTPS; HTTP is for loopback tests only')
    # Requiring the slash avoids accidentally auditing a filename as a directory.
    if not url.path.endswith('/'):
        raise ValueError('Deployment URL must end in the directory slash')
    return urllib.parse.urlunsplit(url)


def inventory(directory: Path) -> tuple[dict, dict[str, dict]]:
    root = directory.resolve()
    identity = verify_payload(root)
    files = {}
    for line in (root / 'SHA256SUMS').read_text(encoding='utf-8').splitlines():
        expected, name = line.split('  ', 1)
        files[name] = {'sha256': expected, 'bytes': (root / name).stat().st_size}
    files['SHA256SUMS'] = {'sha256': digest(root / 'SHA256SUMS'),
                          'bytes': (root / 'SHA256SUMS').stat().st_size}
    return identity, files


def _shell_dependencies(root: Path, files: dict[str, dict]) -> dict:
    external = []
    missing = []
    for name in ('index.html', 'goblin.html'):
        if name not in files:
            continue
        parser = _ResourceLinks()
        parser.feed((root / name).read_text(encoding='utf-8'))
        for value in parser.urls:
            url = urllib.parse.urlsplit(value)
            if url.scheme in ('data', 'blob'):
                continue
            if url.scheme or url.netloc or value.startswith('/'):
                # An absolute host path may leave the immutable version folder.
                external.append({'shell': name, 'reference': value})
                continue
            relative = urllib.parse.unquote(url.path)
            if not relative:
                continue
            canonical = (Path(name).parent / relative).as_posix()
            if canonical not in files:
                missing.append({'shell': name, 'reference': value})
    return {'scope': 'Declared HTML resource links only; dynamic JavaScript requests require the browser gate.',
            'external_or_origin_absolute': external, 'missing_local': missing,
            'self_contained_declarations': not external and not missing}


def _response_digest(response, expected_size: int) -> tuple[str, int, int]:
    encoding = response.headers.get('Content-Encoding', 'identity').strip().lower()
    if encoding not in ('', 'identity', 'gzip'):
        raise _ResponseRefusal('unsupported-encoding',
            f'Unsupported response encoding: {encoding}; request identity or gzip for this audit',
            'Configure the host to honor Accept-Encoding: identity, or serve a complete gzip response, then audit again.')
    declared = response.headers.get('Content-Length')
    length_action = 'Repair the Content-Length header or incomplete transfer, then audit again; matching available bytes alone do not prove a complete HTTP response.'
    if declared is not None and not (declared.strip().isascii() and declared.strip().isdigit()):
        raise _ResponseRefusal('content-length', 'Content-Length is not a nonnegative byte count', length_action)
    counted = _CountedResponse(response)
    source = gzip.GzipFile(fileobj=counted) if encoding == 'gzip' else counted
    hasher = hashlib.sha256()
    size = 0
    try:
        while size <= expected_size:
            block = source.read(min(1024 * 1024, expected_size + 1 - size))
            if not block:
                break
            size += len(block)
            hasher.update(block)
        if size > expected_size:
            raise _ResponseRefusal('oversized-response', 'Response exceeds the sealed uncompressed file size',
                'Publish the complete matching sealed version directory; do not mix files or regenerate its seal to accept changed bytes.')
        if declared is not None and counted.bytes != int(declared):
            raise _ResponseRefusal('content-length', 'Response ended before its declared Content-Length', length_action)
        return hasher.hexdigest(), size, counted.bytes
    finally:
        if source is not counted:
            source.close()


def audit(directory: Path, url: str | None = None, timeout: float = 30.0, *, on_progress=None) -> dict:
    """Audit one explicit deployment. Cancellation preserves completed observations."""
    if not 0 < timeout <= 300:
        raise ValueError('Use a per-request timeout in (0, 300] seconds')
    report = {
        'schema': 'cybersand-web-static-deployment-audit-v1',
        'collected_at': datetime.now(timezone.utc).isoformat(),
        'status': 'passed', 'scope': 'Structural file/HTTP evidence only; no Godot/WASM execution or owner-device acceptance.',
        'next_steps': [], 'checks': [],
        'progress': {'phase': 'starting', 'local_verified': False, 'completed_files': 0,
                     'total_files': None, 'current_file': None, 'missing_file_checked': False},
    }
    try:
        return _audit(directory, url, timeout, report, on_progress)
    except KeyboardInterrupt:
        interrupted = report['progress']['phase']
        report['status'] = 'cancelled'
        report['progress'].update(phase='cancelled', interrupted_phase=interrupted)
        report['checks'].append({'name': 'audit-completed', 'ok': False, 'reason': 'interrupted'})
        for item in (report.get('deployment') or {}).get('files', []):
            if not item['checked']:
                item['interrupted'] = True
        _next_step(report, 'The audit was cancelled. Keep this partial receipt and rerun with a new output path; uncompleted files and checks are not qualified.')
        return report


def _audit(directory: Path, url: str | None, timeout: float, report: dict, on_progress) -> dict:
    root = directory.resolve()
    _progress(report, on_progress, 'local-verification')
    identity, files = inventory(root)
    seal_hash = files['SHA256SUMS']['sha256']
    declarations = _shell_dependencies(root, files)
    report.update({
        'identity': {'profile': identity['profile'], 'source_commit': identity['source_commit'],
                     'source_tree': identity.get('source_tree'), 'has_local_changes': identity.get('has_local_changes'),
                     'application_inputs_sha256': identity['application_inputs_sha256'],
                     'native_sha256': identity['water_runtime']['sha256'], 'seal_sha256': seal_hash},
        'inventory': {'files': len(files), 'bytes': sum(item['bytes'] for item in files.values()),
                      'largest_file': max(files, key=lambda name: files[name]['bytes'])},
        'html_dependencies': declarations,
        'version_directory_suggestion': f"{identity['profile']}-{identity['source_commit'][:12]}-{seal_hash[:16]}",
        'offline': {'route': 'Complete evaluator plus its verified local preview launcher',
                    'internet_required_for_local_files': False, 'local_server_required': True,
                    'service_worker_installed_by_audit': False, 'controlling_worker': None,
                    'controlling_worker_observation': 'Not observed: this HTTP audit cannot inspect the browser controller.',
                    'pwa_disposition': 'REJECT generic cache/PWA toggle; retain no-service-worker baseline',
                    'browser_offline_cache_qualified': False,
                    'cache_eviction_protection_is_a_save': False},
        'deployment': None,
    })
    def check(name, ok, **details):
        report['checks'].append({'name': name, 'ok': bool(ok), **details})
        if not ok:
            report['status'] = 'failed'
            if details.get('action'):
                _next_step(report, details['action'])
    def problem(item, code, action):
        item['problems'].append({'code': code, 'action': action})
        _next_step(report, action)
    check('local-payload-identity-and-seal', True)
    check('declared-html-resources-stay-in-package', declarations['self_contained_declarations'],
          action='Keep declared HTML resources inside this sealed version directory; dynamic requests still require the real-browser gate.')
    shell = identity.get('browser_shell')
    if shell is not None:
        check('shell-declares-no-service-worker', shell.get('service_worker') is False,
              action='Use the evaluator whose shell declares no service worker. This audit never removes a browser worker or site data.')
    _progress(report, on_progress, 'local-inventory', local_verified=True, total_files=len(files))
    if url is None:
        _progress(report, on_progress, 'complete')
        return report
    base = deployment_url(url)
    report['deployment'] = {'url': base, 'files': [], 'timeout_seconds_per_request': timeout,
                            'redirects_allowed': False, 'http_cache_bypassed_by_request': True,
                            'required_isolation': dict(ISOLATION) if identity['profile'] == 'threaded' else {},
                            'service_worker_bypass': 'HTTP client only; not evidence about a browser cache worker.'}
    opener = urllib.request.build_opener(_NoRedirect())
    for name, expected in files.items():
        _progress(report, on_progress, 'http-files', current_file=name)
        suffix = Path(name).suffix.lower()
        item = {'file': name, 'ok': False, 'checked': False, 'problems': [],
                'expected': {**expected, 'mime_types': sorted(MIME_TYPES.get(suffix, set()))}}
        report['deployment']['files'].append(item)
        address = urllib.parse.urljoin(base, urllib.parse.quote(name, safe='/'))
        request = urllib.request.Request(address, headers={
            'Cache-Control': 'no-cache, no-store', 'Pragma': 'no-cache', 'Accept-Encoding': 'identity',
            'User-Agent': 'CyberSand-Static-Audit/1',
        })
        try:
            with opener.open(request, timeout=timeout) as response:
                item.update(http_status=response.status,
                            content_type=response.headers.get('Content-Type', ''),
                            cache_control=response.headers.get('Cache-Control', ''),
                            content_encoding=response.headers.get('Content-Encoding', 'identity'),
                            content_length=response.headers.get('Content-Length'),
                            isolation={key: response.headers.get(key) for key in ISOLATION})
                actual_hash, actual_size, wire_size = _response_digest(response, expected['bytes'])
                item.update(sha256=actual_hash, bytes=actual_size, wire_bytes=wire_size)
                mime = item['content_type'].split(';', 1)[0].strip().lower()
                item['bytes_match'] = actual_hash == expected['sha256'] and actual_size == expected['bytes']
                item['mime_ok'] = suffix not in MIME_TYPES or mime in MIME_TYPES[suffix]
                item['isolation_ok'] = identity['profile'] != 'threaded' or all(
                    item['isolation'][key] == value for key, value in ISOLATION.items())
                item['ok'] = response.status == 200 and item['bytes_match'] and item['mime_ok'] and item['isolation_ok']
                if response.status != 200:
                    problem(item, 'http-status', 'Serve each sealed file directly with HTTP 200 from this version directory, then audit again.')
                if not item['bytes_match']:
                    problem(item, 'identity-mismatch',
                        'Publish the complete matching sealed version directory; do not mix files or regenerate its seal to accept changed bytes.')
                if not item['mime_ok']:
                    problem(item, 'mime', f"Serve {name} with Content-Type {' or '.join(item['expected']['mime_types'])}; disable HTML fallback for application files.")
                if not item['isolation_ok']:
                    problem(item, 'isolation',
                        'Set COOP same-origin, COEP require-corp and CORP same-origin on all threaded responses, including errors, or use a separately sealed compatibility evaluator.')
        except urllib.error.HTTPError as error:
            item.update(http_status=error.code, error=str(error))
            if 300 <= error.code < 400:
                problem(item, 'redirect', 'Use the final immutable version directory URL and serve its files without redirects. No redirect was followed.')
            else:
                problem(item, 'http-status', 'Make every sealed file available at its exact path in this version directory, then audit again.')
            error.close()
        except _ResponseRefusal as error:
            item['error'] = str(error)
            problem(item, error.code, error.action)
        except (EOFError, http.client.HTTPException) as error:
            item['error'] = str(error)
            problem(item, 'incomplete-response',
                'Repair the interrupted or incomplete response, including its Content-Length and compression framing, then audit again with a new report path.')
        except (OSError, ValueError) as error:
            item['error'] = str(error)
            problem(item, 'response-error', 'Check that this server is reachable and sends complete application responses with valid compression, then audit again.')
        item['checked'] = True
        check('deployed-file', item['ok'], file=name)
        report['progress'].update(completed_files=report['progress']['completed_files'] + 1, current_file=None)
    missing = '__cybersand_absent_' + seal_hash + '.wasm'
    _progress(report, on_progress, 'missing-file-check', current_file=missing)
    address = urllib.parse.urljoin(base, missing)
    try:
        with opener.open(urllib.request.Request(address, headers={'Cache-Control': 'no-cache'}), timeout=timeout) as response:
            check('missing-file-refuses-instead-of-spa-rewrite', False, http_status=response.status,
                  action='Return HTTP 404 or 410 for a missing application file; disable SPA/HTML fallback in the version directory.')
    except urllib.error.HTTPError as error:
        absent = error.code in (404, 410)
        check('missing-file-refuses-instead-of-spa-rewrite', absent, http_status=error.code,
              action='Return HTTP 404 or 410 for a missing application file; disable SPA/HTML fallback in the version directory.')
        if identity['profile'] == 'threaded':
            check('missing-file-keeps-isolation-headers', all(error.headers.get(key) == value for key, value in ISOLATION.items()),
                  action='Set COOP same-origin, COEP require-corp and CORP same-origin on all threaded responses, including errors, or use a separately sealed compatibility evaluator.')
        error.close()
    except (OSError, http.client.HTTPException) as error:
        check('missing-file-refuses-instead-of-spa-rewrite', False, error=str(error),
              action='Restore access to the version directory and rerun the missing-file check in a complete audit.')
    _progress(report, on_progress, 'complete', current_file=None, missing_file_checked=True)
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory', required=True, type=Path, help='Exact complete local export or evaluator directory')
    parser.add_argument('--url', help='Deployed directory ending in /; omit for local structure/inventory only')
    parser.add_argument('--output', required=True, type=Path, help='New report file outside the sealed payload')
    parser.add_argument('--timeout-seconds', type=float, default=30)
    parser.add_argument('--progress', action='store_true', help='Show bounded phase/file progress on stderr; Ctrl-C writes a cancelled partial report')
    args = parser.parse_args()
    output = args.output.resolve()
    if output.is_relative_to(args.directory.resolve()):
        parser.error('Write audit evidence outside the sealed application directory')
    if output.exists():
        parser.error('Refusing to overwrite an existing audit report')
    def progress(state):
        phase = state['phase']
        if phase == 'http-files':
            message = f"[{state['completed_files']}/{state['total_files']}] Checking {state['current_file']}"
        elif phase == 'local-verification':
            message = 'Verifying the local package identity and seal'
        elif phase == 'local-inventory':
            message = f"Verified local package: {state['total_files']} files"
        elif phase == 'missing-file-check':
            message = 'Checking missing-file refusal and required error headers'
        else:
            message = 'Audit complete'
        print(message, file=sys.stderr, flush=True)
    try:
        report = audit(args.directory, args.url, args.timeout_seconds, on_progress=progress if args.progress else None)
    except (OSError, ValueError, TypeError, KeyError) as error:
        report = {'schema': 'cybersand-web-static-deployment-audit-v1', 'status': 'refused',
                  'scope': 'Structural file/HTTP evidence only', 'error': str(error),
                  'next_steps': ['Check the requested directory, URL and timeout. Use an intact complete evaluator; do not regenerate a seal to bypass identity failures.']}
    output.parent.mkdir(parents=True, exist_ok=True)
    with output.open('x', encoding='utf-8') as stream:
        stream.write(json.dumps(report, indent=2) + '\n')
    print(json.dumps({'status': report['status'], 'report': str(output), 'scope': report['scope'],
                      'progress': report.get('progress'), 'next_steps': report['next_steps']}, indent=2))
    if report['status'] == 'cancelled':
        return 130
    return 0 if report['status'] == 'passed' else 1


if __name__ == '__main__':
    sys.exit(main())
