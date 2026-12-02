"""Negative delivery controls: stale exports and unsafe preview paths refuse."""
from __future__ import annotations

from functools import partial
from http.server import ThreadingHTTPServer
import hashlib
import json
from pathlib import Path
import sys
import tempfile
import threading
import unittest
import urllib.error
import urllib.request
import zipfile

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from package_web import package, verify_export
from serve_web import WebHandler


class WebDeliveryTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.export = self.root/'export'
        self.export.mkdir()
        for name in ('index.html','index.js','index.wasm','index.pck','THIRD_PARTY_NOTICES.md','LICENSE_STATUS.md'):
            (self.export/name).write_bytes(('fixture:'+name).encode())
        (self.export/'build-info.json').write_text(json.dumps({'source_commit':'a'*40,'profile':'compat'}))
        self.seal()

    def tearDown(self): self.temporary.cleanup()

    def seal(self):
        (self.export/'SHA256SUMS').write_text(''.join(
            f'{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.name}\n'
            for p in sorted(self.export.iterdir()) if p.is_file() and p.name!='SHA256SUMS'))

    def test_stale_pck_refused(self):
        (self.export/'index.pck').write_bytes(b'changed-after-export')
        with self.assertRaisesRegex(ValueError,'checksum'): verify_export(self.export)

    def test_unsealed_file_refused(self):
        (self.export/'unexpected.js').write_bytes(b'not-in-build')
        with self.assertRaisesRegex(ValueError,'unsealed'): verify_export(self.export)

    def test_manifest_escape_refused(self):
        outside=self.root/'outside'
        outside.write_bytes(b'outside')
        with (self.export/'SHA256SUMS').open('a') as stream:
            stream.write(hashlib.sha256(b'outside').hexdigest()+'  ../outside\n')
        with self.assertRaisesRegex(ValueError,'path'): verify_export(self.export)

    def test_archive_roundtrip_and_no_overwrite(self):
        output=self.root/'evaluator.zip'
        receipt=package(self.export,output)
        self.assertEqual(receipt['sha256'],hashlib.sha256(output.read_bytes()).hexdigest())
        with zipfile.ZipFile(output) as archive:
            self.assertEqual(archive.read('CyberSand-Web-compat/index.wasm'),b'fixture:index.wasm')
            self.assertIn('CyberSand-Web-compat/Open CyberSand.cmd',archive.namelist())
            self.assertIn('Cross-Origin-Embedder-Policy',archive.read('CyberSand-Web-compat/Start-WebPreview.ps1').decode())
            self.assertIn('Cross-Origin-Embedder-Policy',archive.read('CyberSand-Web-compat/hosting/_headers.example').decode())
            sizes=json.loads(archive.read('CyberSand-Web-compat/hosting/HOST-FILE-SIZES.json'))
            self.assertEqual(sizes['files']['index.wasm'],len(b'fixture:index.wasm'))
        with self.assertRaisesRegex(ValueError,'overwrite'): package(self.export,output)

    def test_wrong_browser_export_identity_refused(self):
        evidence=self.root/'report.json'
        evidence.write_text(json.dumps({'build_info':{'source_commit':'b'*40,'profile':'compat'}}))
        with self.assertRaisesRegex(ValueError,'identify this export'):
            package(self.export,self.root/'wrong.zip',evidence)

    def test_preview_headers_mime_and_path_boundary(self):
        secret=self.root/'outside.txt';secret.write_text('outside')
        (self.export/'leak.txt').symlink_to(secret)
        (self.export/'empty-directory').mkdir()
        class QuietHandler(WebHandler):
            def log_message(self,*args): pass
        server=ThreadingHTTPServer(('127.0.0.1',0),partial(QuietHandler,directory=str(self.export)))
        thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
        origin=f'http://127.0.0.1:{server.server_port}'
        try:
            with urllib.request.urlopen(origin+'/index.wasm') as response:
                self.assertEqual(response.headers['Content-Type'],'application/wasm')
                self.assertEqual(response.headers['Cross-Origin-Opener-Policy'],'same-origin')
                self.assertEqual(response.headers['Cross-Origin-Embedder-Policy'],'require-corp')
            for suffix in ('/leak.txt','/empty-directory/'):
                with self.assertRaises(urllib.error.HTTPError) as error:
                    urllib.request.urlopen(origin+suffix)
                self.assertEqual(error.exception.code,404)
        finally:
            server.shutdown();server.server_close();thread.join(timeout=5)

    def test_plain_host_control_omits_all_isolation_headers(self):
        class PlainHandler(WebHandler):
            isolation_headers=False
            def log_message(self,*args): pass
        server=ThreadingHTTPServer(('127.0.0.1',0),partial(PlainHandler,directory=str(self.export)))
        thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
        try:
            origin=f'http://127.0.0.1:{server.server_port}'
            with urllib.request.urlopen(origin+'/index.wasm') as response:
                self.assertEqual(response.headers['Content-Type'],'application/wasm')
                for header in ('Cross-Origin-Opener-Policy','Cross-Origin-Embedder-Policy','Cross-Origin-Resource-Policy'):
                    self.assertNotIn(header,response.headers)
            with urllib.request.urlopen(origin+'/__cybersand_health') as response:
                self.assertFalse(json.load(response)['cross_origin_isolation_headers'])
        finally:
            server.shutdown();server.server_close();thread.join(timeout=5)


if __name__=='__main__': unittest.main()
