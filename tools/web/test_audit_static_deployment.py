"""Exact local/HTTP package controls; synthetic bytes do not qualify Godot."""
from __future__ import annotations

from contextlib import contextmanager
import gzip
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import tempfile
import threading
import unittest
import urllib.parse

from audit_static_deployment import ISOLATION, audit, deployment_url


class StaticDeploymentTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.export = self.root / 'export'
        self.export.mkdir()
        contents = {
            'index.html': b'<!doctype html><script src="index.js"></script><script type="module" src="ux_fixture.mjs"></script><canvas></canvas>',
            'index.js': b'window.syntheticStaticFixture = true;',
            'ux_fixture.mjs': b'export const syntheticStaticFixture = true;',
            'index.wasm': b'\0asm\x01\0\0\0', 'index.side.wasm': b'\0asm\x01\0\0\0',
            'index.pck': b'synthetic package, not a Godot runtime',
            'THIRD_PARTY_NOTICES.md': b'synthetic fixture', 'LICENSE_STATUS.md': b'synthetic fixture',
        }
        for name, data in contents.items():
            (self.export / name).write_bytes(data)
        self.native_name = 'libcybersand_native.web.nothreads.wasm'
        native = b'synthetic native identity'
        (self.export / self.native_name).write_bytes(native)
        inputs = {'project.godot': hashlib.sha256(b'synthetic project').hexdigest()}
        inputs_hash = hashlib.sha256(json.dumps(inputs, sort_keys=True, separators=(',', ':')).encode()).hexdigest()
        common = {'profile': 'compat', 'source_commit': 'a' * 40, 'source_tree': 'b' * 40, 'has_local_changes': False}
        self.application = {**common, 'input_count': len(inputs), 'inputs': inputs, 'inputs_sha256': inputs_hash}
        self.identity = {**common, 'application_source_manifest': 'web-application-source.json',
                         'application_inputs_sha256': inputs_hash, 'rapier': 'disabled',
                         'water_runtime': {'profile': 'compat', 'source_commit': common['source_commit'],
                                           'artifact': self.native_name, 'size': len(native),
                                           'sha256': hashlib.sha256(native).hexdigest()}}
        self.seal()

    def tearDown(self):
        self.temporary.cleanup()

    def seal(self):
        (self.export / 'build-info.json').write_text(json.dumps(self.identity), encoding='utf-8')
        (self.export / 'web-application-source.json').write_text(json.dumps(self.application), encoding='utf-8')
        (self.export / 'SHA256SUMS').write_text(''.join(
            hashlib.sha256(path.read_bytes()).hexdigest() + '  ' + path.name + '\n'
            for path in sorted(self.export.iterdir()) if path.name != 'SHA256SUMS'), encoding='utf-8')

    def threaded(self):
        name = 'libcybersand_native.web.threads.wasm'
        (self.export / self.native_name).rename(self.export / name)
        self.identity['profile'] = self.application['profile'] = 'threaded'
        self.identity['water_runtime'].update(profile='threaded', artifact=name)
        self.seal()

    @contextmanager
    def host(self, *, isolated=False, replacements=None, mime_overrides=None, redirect=None,
             missing_rewrite=False, gzip_files=False):
        root = self.export
        replacements = replacements or {}
        mime_overrides = mime_overrides or {}
        requests = []
        class Handler(BaseHTTPRequestHandler):
            def log_message(self, *args):
                pass

            def do_GET(self):
                path = urllib.parse.unquote(urllib.parse.urlsplit(self.path).path).removeprefix('/version/')
                requests.append(path)
                if path == redirect:
                    self.send_response(302)
                    self.send_header('Location', '/another-build/' + path)
                    self.end_headers()
                    return
                file = root / path
                present = file.is_file()
                data = replacements.get(path, file.read_bytes() if present else b'missing')
                if missing_rewrite and not present:
                    data = (root / 'index.html').read_bytes()
                self.send_response(200 if present or missing_rewrite else 404)
                suffix = file.suffix
                mime = {'.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.wasm': 'application/wasm',
                        '.pck': 'application/octet-stream', '.json': 'application/json'}.get(suffix, 'text/plain')
                self.send_header('Content-Type', mime_overrides.get(path, mime))
                self.send_header('Cache-Control', 'no-store')
                if isolated:
                    for key, value in ISOLATION.items():
                        self.send_header(key, value)
                if gzip_files and present:
                    data = gzip.compress(data)
                    self.send_header('Content-Encoding', 'gzip')
                self.send_header('Content-Length', str(len(data)))
                self.end_headers()
                self.wfile.write(data)
        server = ThreadingHTTPServer(('127.0.0.1', 0), Handler)
        thread = threading.Thread(target=server.serve_forever, kwargs={'poll_interval': .01}, daemon=True)
        thread.start()
        try:
            yield f'http://127.0.0.1:{server.server_port}/version/', requests
        finally:
            server.shutdown(); server.server_close(); thread.join(timeout=3)

    def test_local_inventory_reuses_original_verifier_and_names_limits(self):
        result = audit(self.export)
        self.assertEqual(result['status'], 'passed')
        self.assertEqual(result['identity']['native_sha256'], self.identity['water_runtime']['sha256'])
        self.assertIn('no Godot/WASM execution', result['scope'])
        self.assertIsNone(result['deployment'])
        self.assertFalse(result['offline']['browser_offline_cache_qualified'])
        self.assertTrue(result['offline']['local_server_required'])
        (self.export / 'index.pck').write_bytes(b'corrupted')
        with self.assertRaisesRegex(ValueError, 'checksum'):
            audit(self.export)

    def test_plain_static_compatibility_and_isolated_threaded(self):
        with self.host() as (url, _):
            result = audit(self.export, url)
        self.assertEqual(result['status'], 'passed')
        self.threaded()
        with self.host(isolated=True) as (url, _):
            result = audit(self.export, url)
        self.assertEqual(result['status'], 'passed')

    def test_threaded_requires_isolation_on_payload_and_error(self):
        self.threaded()
        with self.host() as (url, _):
            result = audit(self.export, url)
        self.assertEqual(result['status'], 'failed')
        self.assertFalse(result['deployment']['files'][0]['isolation_ok'])
        self.assertFalse(next(check for check in result['checks'] if check['name'] == 'missing-file-keeps-isolation-headers')['ok'])

    def test_stale_mixed_pck_is_identified_without_resealing(self):
        with self.host(replacements={'index.pck': b'stale package of different build'}) as (url, _):
            result = audit(self.export, url)
        self.assertEqual(result['status'], 'failed')
        pck = next(item for item in result['deployment']['files'] if item['file'] == 'index.pck')
        self.assertFalse(pck['bytes_match'])
        self.assertEqual(len([item for item in result['deployment']['files'] if not item['ok']]), 1)

    def test_host_must_not_rewrite_missing_wasm_to_html(self):
        with self.host(missing_rewrite=True) as (url, _):
            result = audit(self.export, url)
        self.assertEqual(result['status'], 'failed')
        self.assertFalse(result['checks'][-1]['ok'])

    def test_wrong_mime_and_redirect_are_refused(self):
        with self.host(mime_overrides={'index.wasm': 'text/html', 'ux_fixture.mjs': 'text/plain'}, redirect='index.js') as (url, requests):
            result = audit(self.export, url)
        self.assertEqual(result['status'], 'failed')
        wasm = next(item for item in result['deployment']['files'] if item['file'] == 'index.wasm')
        script = next(item for item in result['deployment']['files'] if item['file'] == 'index.js')
        module = next(item for item in result['deployment']['files'] if item['file'] == 'ux_fixture.mjs')
        self.assertFalse(wasm['mime_ok'])
        self.assertFalse(module['mime_ok'])
        self.assertIn('302', script['error'])
        self.assertFalse(any('another-build' in path for path in requests))

    def test_gzip_compares_exact_uncompressed_bytes(self):
        with self.host(gzip_files=True) as (url, _):
            result = audit(self.export, url)
        self.assertEqual(result['status'], 'passed')
        self.assertTrue(all(item['content_encoding'] == 'gzip' for item in result['deployment']['files']))

    def test_longer_response_refuses_without_unbounded_read(self):
        with self.host(replacements={'index.pck': b'x' * 100000}) as (url, _):
            result = audit(self.export, url)
        pck = next(item for item in result['deployment']['files'] if item['file'] == 'index.pck')
        self.assertFalse(pck['ok'])
        self.assertIn('exceeds', pck['error'])

    def test_html_cannot_rely_on_another_version_directory(self):
        (self.export / 'index.html').write_text('<script src="/current/index.js"></script><script src="https://example.org/other.js"></script>')
        self.seal()
        result = audit(self.export)
        self.assertEqual(result['status'], 'failed')
        self.assertEqual(len(result['html_dependencies']['external_or_origin_absolute']), 2)

    def test_url_requires_no_credentials_or_implicit_filename_directory(self):
        for url in ['https://u:p@example.org/a/', 'https://example.org/a/?token=x',
                    'https://example.org/a/#profile', 'file:///a/', 'http://example.org/a/',
                    'https://example.org/index.html']:
            with self.subTest(url=url), self.assertRaises(ValueError):
                deployment_url(url)
        self.assertEqual(deployment_url('http://127.0.0.1:8000/version/'), 'http://127.0.0.1:8000/version/')


if __name__ == '__main__':
    unittest.main()
