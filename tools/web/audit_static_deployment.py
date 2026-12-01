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


def _response_digest(response, expected_size: int) -> tuple[str, int]:
    encoding = response.headers.get('Content-Encoding', 'identity').strip().lower()
    if encoding not in ('', 'identity', 'gzip'):
        raise ValueError(f'Unsupported response encoding: {encoding}; request identity or gzip for this audit')
    source = gzip.GzipFile(fileobj=response) if encoding == 'gzip' else response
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
            raise ValueError('Response exceeds the sealed uncompressed file size')
        return hasher.hexdigest(), size
    finally:
        if source is not response:
            source.close()


def audit(directory: Path, url: str | None = None, timeout: float = 30.0) -> dict:
    if timeout <= 0 or timeout > 300:
        raise ValueError('Use a per-request timeout in (0, 300] seconds')
    root = directory.resolve()
    identity, files = inventory(root)
    seal_hash = files['SHA256SUMS']['sha256']
    declarations = _shell_dependencies(root, files)
    report = {
        'schema': 'cybersand-web-static-deployment-audit-v1',
        'collected_at': datetime.now(timezone.utc).isoformat(),
        'status': 'passed', 'scope': 'Structural file/HTTP evidence only; no Godot/WASM execution or owner-device acceptance.',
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
        'deployment': None, 'checks': [],
    }
    def check(name, ok, **details):
        report['checks'].append({'name': name, 'ok': bool(ok), **details})
        if not ok:
            report['status'] = 'failed'
    check('local-payload-identity-and-seal', True)
    check('declared-html-resources-stay-in-package', declarations['self_contained_declarations'])
    shell = identity.get('browser_shell')
    if shell is not None:
        check('shell-declares-no-service-worker', shell.get('service_worker') is False)
    if url is None:
        return report
    base = deployment_url(url)
    report['deployment'] = {'url': base, 'files': [], 'timeout_seconds_per_request': timeout,
                            'redirects_allowed': False, 'http_cache_bypassed_by_request': True,
                            'service_worker_bypass': 'HTTP client only; not evidence about a browser cache worker.'}
    opener = urllib.request.build_opener(_NoRedirect())
    for name, expected in files.items():
        item = {'file': name, 'ok': False}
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
                            isolation={key: response.headers.get(key) for key in ISOLATION})
                actual_hash, actual_size = _response_digest(response, expected['bytes'])
                item.update(sha256=actual_hash, bytes=actual_size)
                mime = item['content_type'].split(';', 1)[0].strip().lower()
                suffix = Path(name).suffix.lower()
                item['bytes_match'] = actual_hash == expected['sha256'] and actual_size == expected['bytes']
                item['mime_ok'] = suffix not in MIME_TYPES or mime in MIME_TYPES[suffix]
                item['isolation_ok'] = identity['profile'] != 'threaded' or all(
                    item['isolation'][key] == value for key, value in ISOLATION.items())
                item['ok'] = response.status == 200 and item['bytes_match'] and item['mime_ok'] and item['isolation_ok']
        except (OSError, ValueError, urllib.error.URLError) as error:
            item['error'] = str(error)
        check('deployed-file', item['ok'], file=name)
    missing = '__cybersand_absent_' + seal_hash + '.wasm'
    address = urllib.parse.urljoin(base, missing)
    try:
        with opener.open(urllib.request.Request(address, headers={'Cache-Control': 'no-cache'}), timeout=timeout) as response:
            check('missing-file-refuses-instead-of-spa-rewrite', False, http_status=response.status)
    except urllib.error.HTTPError as error:
        absent = error.code in (404, 410)
        check('missing-file-refuses-instead-of-spa-rewrite', absent, http_status=error.code)
        if identity['profile'] == 'threaded':
            check('missing-file-keeps-isolation-headers', all(error.headers.get(key) == value for key, value in ISOLATION.items()))
        error.close()
    except OSError as error:
        check('missing-file-refuses-instead-of-spa-rewrite', False, error=str(error))
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory', required=True, type=Path, help='Exact complete local export or evaluator directory')
    parser.add_argument('--url', help='Deployed directory ending in /; omit for local structure/inventory only')
    parser.add_argument('--output', required=True, type=Path, help='New report file outside the sealed payload')
    parser.add_argument('--timeout-seconds', type=float, default=30)
    args = parser.parse_args()
    output = args.output.resolve()
    if output.is_relative_to(args.directory.resolve()):
        parser.error('Write audit evidence outside the sealed application directory')
    if output.exists():
        parser.error('Refusing to overwrite an existing audit report')
    try:
        report = audit(args.directory, args.url, args.timeout_seconds)
    except (OSError, ValueError, TypeError, KeyError) as error:
        report = {'schema': 'cybersand-web-static-deployment-audit-v1', 'status': 'refused',
                  'scope': 'Structural file/HTTP evidence only', 'error': str(error)}
    output.parent.mkdir(parents=True, exist_ok=True)
    with output.open('x', encoding='utf-8') as stream:
        stream.write(json.dumps(report, indent=2) + '\n')
    print(json.dumps({'status': report['status'], 'report': str(output), 'scope': report['scope']}, indent=2))
    return 0 if report['status'] == 'passed' else 1


if __name__ == '__main__':
    sys.exit(main())
