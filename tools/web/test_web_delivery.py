"""Negative delivery controls: stale exports and unsafe preview paths refuse."""
from __future__ import annotations

from functools import partial
from http.server import ThreadingHTTPServer
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
import time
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
        # Synthetic bytes qualify packaging/HTTP identity, not Godot execution.
        for name in ('index.html','index.js','index.wasm','index.side.wasm','index.pck',
                     'THIRD_PARTY_NOTICES.md','LICENSE_STATUS.md'):
            (self.export/name).write_bytes(('fixture:'+name).encode())
        self.native = 'libcybersand_native.web.nothreads.wasm'
        native_bytes = b'\0asm\x01\0\0\0'
        (self.export/self.native).write_bytes(native_bytes)
        inputs = {'project.godot':hashlib.sha256(b'synthetic-project').hexdigest(),
                  'scripts/main.gd':hashlib.sha256(b'extends Node\n').hexdigest()}
        inputs_hash = hashlib.sha256(json.dumps(inputs,sort_keys=True,separators=(',',':')).encode()).hexdigest()
        common = {'source_commit':'a'*40,'source_tree':'b'*40,'profile':'compat','has_local_changes':False}
        self.application = {**common,'schema_version':1,'inputs':inputs,'input_count':len(inputs),
                            'inputs_sha256':inputs_hash,'source_identity_kind':'synthetic-packaging-fixture'}
        self.identity = {**common,'application_source_manifest':'web-application-source.json',
                         'application_inputs_sha256':inputs_hash,'rapier':'disabled','rapier_sha256':None,
                         'water_runtime':{'schema_version':2,'source_commit':common['source_commit'],
                             'profile':'compat','artifact':self.native,'size':len(native_bytes),
                             'sha256':hashlib.sha256(native_bytes).hexdigest()}}
        self.write_identities()
        self.seal()

    def tearDown(self): self.temporary.cleanup()

    def seal(self):
        (self.export/'SHA256SUMS').write_text(''.join(
            f'{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.relative_to(self.export).as_posix()}\n'
            for p in sorted(self.export.rglob('*')) if p.is_file() and p.name!='SHA256SUMS'))

    def write_identities(self):
        (self.export/'build-info.json').write_text(json.dumps(self.identity),encoding='utf-8')
        (self.export/'web-application-source.json').write_text(json.dumps(self.application),encoding='utf-8')

    def add_shell(self):
        assets = {'browser_shell.mjs':'cybersand-browser.js','browser_shell.css':'cybersand-browser.css'}
        inputs = {}
        for source,target in assets.items():
            data = b'export const syntheticFixture = true;\n' if target.endswith('.js') else b'body { color: white; }\n'
            (self.export/target).write_bytes(data)
            inputs[source] = hashlib.sha256(data).hexdigest()
        self.identity['browser_shell'] = {'schema':'cybersand-web-browser-shell-v1',
            'inputs':inputs,'assets':list(assets.values()),'service_worker':False}
        self.write_identities()
        self.seal()

    def add_lab(self):
        self.add_shell()
        names = ['ux_lab.mjs', 'ux_lab.css', 'ux_display_input.mjs', 'ux_display_input.css',
                 'ux_files.mjs', 'ux_files.css', 'ux_offline_share.mjs']
        inputs = {}
        for name in names:
            data = b'/* synthetic UX packaging fixture */\n'
            (self.export/name).write_bytes(data)
            inputs[name] = hashlib.sha256(data).hexdigest()
        self.identity['browser_shell']['ux_lab'] = {
            'schema':'cybersand-web-ux-assets-v1','enabled_by':'web_ux=1',
            'reference_size':[1280,800],'service_worker':False,'assets':names,'inputs':inputs,
        }
        self.write_identities()
        self.seal()

    def set_profile(self, profile):
        """Configure this same sealed synthetic fixture for either native profile."""
        if profile not in ('compat','threaded'):
            raise ValueError('Unsupported synthetic fixture profile')
        native = 'libcybersand_native.web.'+('nothreads' if profile=='compat' else 'threads')+'.wasm'
        if native != self.native:
            (self.export/self.native).rename(self.export/native)
        self.native = native
        self.identity['profile'] = self.application['profile'] = profile
        self.identity['water_runtime'].update(profile=profile,artifact=native)
        self.write_identities()
        self.seal()

    def test_valid_exact_identity_in_each_profile(self):
        self.assertEqual(verify_export(self.export),self.identity)
        self.set_profile('threaded')
        self.assertEqual(verify_export(self.export),self.identity)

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

    def test_missing_required_side_module_refused_even_after_resealing(self):
        (self.export/'index.side.wasm').unlink()
        self.seal()
        with self.assertRaisesRegex(ValueError,'required file'): verify_export(self.export)

    def test_resealed_application_identity_mismatch_refused(self):
        original = self.application.copy()
        for key,value in [('source_commit','c'*40),('source_tree','d'*40),
                          ('profile','threaded'),('has_local_changes',True)]:
            with self.subTest(key=key):
                self.application = {**original,key:value}
                self.write_identities(); self.seal()
                with self.assertRaisesRegex(ValueError,'source/runtime identity mismatch'):
                    verify_export(self.export)

    def test_resealed_application_input_inventory_mismatch_refused(self):
        self.application['inputs']['scripts/main.gd'] = hashlib.sha256(b'different-source').hexdigest()
        self.write_identities(); self.seal()
        with self.assertRaisesRegex(ValueError,'manifest digest'): verify_export(self.export)
        self.application['inputs'] = {}
        self.application['input_count'] = 0
        self.write_identities(); self.seal()
        with self.assertRaisesRegex(ValueError,'complete input inventory'): verify_export(self.export)

    def test_resealed_malformed_matching_identity_leaf_types_refused(self):
        original_identity = json.loads(json.dumps(self.identity))
        original_application = json.loads(json.dumps(self.application))
        cases = [
            ('source_commit',int('1'*40)),
            ('source_tree','b'*39),('source_tree',42),('source_tree',[]),
            ('has_local_changes','false'),('has_local_changes',0),('has_local_changes',[]),
        ]
        for key,value in cases:
            with self.subTest(key=key,value=value):
                self.identity = {**original_identity,key:value}
                self.application = {**original_application,key:value}
                self.identity['water_runtime'] = {**original_identity['water_runtime'],
                                                  'source_commit':self.identity['source_commit']}
                self.write_identities(); self.seal()
                # Matching invalid fields must not become a valid identity.
                with self.assertRaises(ValueError): verify_export(self.export)

    def test_resealed_application_only_dirty_type_refused(self):
        # Numeric equality must not conceal an invalid application field.
        for valid,malformed in ((False,0),(True,1),(False,'false'),(False,[])):
            with self.subTest(build_dirty=valid,application_dirty=malformed):
                self.identity['has_local_changes'] = valid
                self.application['has_local_changes'] = malformed
                self.write_identities(); self.seal()
                with self.assertRaises(ValueError): verify_export(self.export)

    def test_resealed_inventory_leaf_types_refused(self):
        for count in (2.0,'2',True):
            with self.subTest(input_count=count):
                self.application['input_count'] = count
                self.write_identities(); self.seal()
                with self.assertRaisesRegex(ValueError,'input inventory'): verify_export(self.export)
        self.application['input_count'] = len(self.application['inputs'])
        self.application['inputs']['scripts/main.gd'] = int('1'*64)
        encoded = json.dumps(self.application['inputs'],sort_keys=True,separators=(',',':')).encode()
        self.application['inputs_sha256'] = self.identity['application_inputs_sha256'] = hashlib.sha256(encoded).hexdigest()
        self.write_identities(); self.seal()
        with self.assertRaisesRegex(ValueError,'input digests'): verify_export(self.export)

    def test_source_archive_unknown_tree_and_dirty_state_remain_explicit(self):
        for key in ('source_tree','has_local_changes'):
            self.identity[key] = self.application[key] = None
        self.write_identities(); self.seal()
        self.assertEqual(verify_export(self.export),self.identity)

    def test_malformed_identity_objects_refuse_informatively(self):
        for name in ('build-info.json','web-application-source.json'):
            for malformed in (None,[],['not-an-object']):
                with self.subTest(name=name,malformed=malformed):
                    self.write_identities()
                    (self.export/name).write_text(json.dumps(malformed),encoding='utf-8')
                    self.seal()
                    with self.assertRaisesRegex(ValueError,'JSON object'): verify_export(self.export)
        self.write_identities()
        original = self.identity['water_runtime']
        for malformed in (None,[],42):
            with self.subTest(native=malformed):
                self.identity['water_runtime'] = malformed
                self.write_identities(); self.seal()
                with self.assertRaisesRegex(ValueError,'Native runtime identity'): verify_export(self.export)
        self.identity['water_runtime'] = original

    def test_resealed_wrong_native_bytes_size_and_profile_refused(self):
        original = self.identity['water_runtime'].copy()
        for key,value in [('sha256','f'*64),('size',original['size']+1),
                          ('size',float(original['size'])),('profile','threaded'),
                          ('source_commit','e'*40),('artifact','libcybersand_native.web.threads.wasm')]:
            with self.subTest(key=key):
                self.identity['water_runtime'] = {**original,key:value}
                self.write_identities(); self.seal()
                with self.assertRaisesRegex(ValueError,'Native runtime identity'): verify_export(self.export)
        self.identity['water_runtime'] = original
        self.write_identities()
        (self.export/self.native).write_bytes(b'changed native bytes, resealed without changing declared identity')
        self.seal()
        with self.assertRaisesRegex(ValueError,'Native runtime identity'): verify_export(self.export)

    def test_undeclared_or_mismatched_rapier_refused(self):
        self.identity.pop('rapier')
        self.identity.pop('rapier_sha256')
        self.write_identities(); self.seal()
        with self.assertRaisesRegex(ValueError,'Rapier runtime identity'): verify_export(self.export)
        rapier = b'\0asm\x01\0\0\0'
        (self.export/'godot_rapier.wasm').write_bytes(rapier)
        self.identity.update(rapier='synthetic-fixture',rapier_sha256=hashlib.sha256(rapier).hexdigest())
        self.write_identities(); self.seal()
        self.assertEqual(verify_export(self.export),self.identity)
        (self.export/'godot_rapier.wasm').unlink()
        self.seal()
        with self.assertRaisesRegex(ValueError,'Rapier runtime identity'): verify_export(self.export)

    def test_resealed_shell_asset_change_or_omission_refused(self):
        self.add_shell()
        self.assertEqual(verify_export(self.export),self.identity)
        original = (self.export/'cybersand-browser.css').read_bytes()
        (self.export/'cybersand-browser.css').write_bytes(b'changed shell styles')
        self.seal()
        with self.assertRaisesRegex(ValueError,'shell asset'): verify_export(self.export)
        (self.export/'cybersand-browser.css').write_bytes(original)
        (self.export/'cybersand-browser.js').unlink()
        self.seal()
        with self.assertRaisesRegex(ValueError,'shell asset'): verify_export(self.export)

    def test_malformed_shell_declaration_refused(self):
        self.add_shell()
        original = self.identity['browser_shell']
        for malformed in ([],{}, {**original,'assets':['cybersand-browser.js']},
                          {**original,'assets':'cybersand-browser.js|cybersand-browser.css'},
                          {**original,'assets':['cybersand-browser.js|cybersand-browser.css']},
                          {**original,'inputs':[]}):
            with self.subTest(shell=malformed):
                self.identity['browser_shell'] = malformed
                self.write_identities(); self.seal()
                with self.assertRaisesRegex(ValueError,'Browser shell identity'): verify_export(self.export)

    def test_archive_roundtrip_and_no_overwrite(self):
        output=self.root/'evaluator.zip'
        receipt=package(self.export,output)
        self.assertEqual(receipt['sha256'],hashlib.sha256(output.read_bytes()).hexdigest())
        with zipfile.ZipFile(output) as archive:
            self.assertEqual(archive.read('CyberSand-Web-compat/index.wasm'),b'fixture:index.wasm')
            self.assertIn('CyberSand-Web-compat/Open CyberSand.cmd',archive.namelist())
            self.assertIn('CyberSand-Web-compat/payload_integrity.py',archive.namelist())
            self.assertNotIn('CyberSand-Web-compat/Open CyberSand UX Lab.cmd',archive.namelist())
            self.assertIn('Cross-Origin-Embedder-Policy',archive.read('CyberSand-Web-compat/Start-WebPreview.ps1').decode())
            self.assertIn('Cross-Origin-Embedder-Policy',archive.read('CyberSand-Web-compat/hosting/_headers.example').decode())
            sizes=json.loads(archive.read('CyberSand-Web-compat/hosting/HOST-FILE-SIZES.json'))
            self.assertEqual(sizes['files']['index.wasm'],len(b'fixture:index.wasm'))
        with self.assertRaisesRegex(ValueError,'overwrite'): package(self.export,output)

    def test_lab_archive_adds_only_explicit_sealed_launchers_and_guide(self):
        self.add_lab()
        output = self.root/'lab-evaluator.zip'
        receipt = package(self.export,output)
        with zipfile.ZipFile(output) as archive:
            ordinary = archive.read('CyberSand-Web-compat/Open CyberSand.cmd').decode()
            lab = archive.read('CyberSand-Web-compat/Open CyberSand UX Lab.cmd').decode()
            shell = archive.read('CyberSand-Web-compat/open-cybersand-ux-lab.sh').decode()
            guide = archive.read('CyberSand-Web-compat/UX-LAB-START.txt').decode()
            self.assertNotIn('-UXLab', ordinary)
            self.assertIn('-UXLab', lab)
            self.assertIn('--open --ux-lab', shell)
            self.assertIn('Profile: COMPAT', guide)
            self.assertIn('Application: '+'a'*40, guide)
            self.assertNotIn('@SOURCE@', guide)
            archive.extractall(self.root/'lab-extraction')
        folder = self.root/'lab-extraction/CyberSand-Web-compat'
        for name in ['Open CyberSand UX Lab.cmd','open-cybersand-ux-lab.sh','UX-LAB-START.txt']:
            self.assertEqual(receipt['files'][name]['sha256'],hashlib.sha256((folder/name).read_bytes()).hexdigest())
        self.assertEqual(verify_export(folder),receipt['build_info'])
        self.assertEqual(len(receipt['build_info']['browser_shell']['ux_lab']['assets']),7)

    def test_extracted_lab_preview_keeps_origin_and_verifies_before_listening(self):
        self.add_lab()
        output = self.root/'lab-evaluator.zip'
        receipt = package(self.export,output)
        with zipfile.ZipFile(output) as archive:
            archive.extractall(self.root/'lab-extraction')
        folder = self.root/'lab-extraction/CyberSand-Web-compat'
        working = self.root/'unrelated'; working.mkdir()
        environment = {key:value for key,value in os.environ.items() if not key.startswith('PYTHON')}
        ready = self.root/'lab-ready.json'
        command = [sys.executable,'-E','-s',str(folder/'serve_web.py'),'--ux-lab','--port','0',
                   '--ready-file',str(ready),'--duration','10']
        child = subprocess.Popen(command,cwd=working,env=environment,
                                 stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
        try:
            until = time.monotonic()+10
            while not ready.is_file() and child.poll() is None and time.monotonic()<until:
                time.sleep(.02)
            self.assertTrue(ready.is_file(),'Extracted LAB server did not become ready')
            state = json.loads(ready.read_text())
            self.assertTrue(state['ux_lab'])
            self.assertEqual(state['launch_url'],state['url']+'?web_ux=1')
            self.assertNotIn('?',state['url'])
            with urllib.request.urlopen(state['launch_url'],timeout=3) as response:
                self.assertEqual(response.read(),(folder/'index.html').read_bytes())
                self.assertEqual(response.headers['Cross-Origin-Embedder-Policy'],'require-corp')
        finally:
            if child.poll() is None: child.terminate()
            log,_ = child.communicate(timeout=5)
        self.assertIn('Experimental UX laboratory (Draft/HOLD):',log)
        self.assertFalse((folder/'__pycache__').exists())
        self.assertEqual(verify_export(folder),receipt['build_info'])
        # The opt-in must not make modified UX bytes runnable or open a listener.
        (folder/'ux_lab.mjs').write_bytes(b'changed bytes')
        refused_ready = self.root/'refused-ready.json'
        failed = subprocess.run([sys.executable,'-E','-s',str(folder/'serve_web.py'),'--ux-lab',
            '--port','0','--ready-file',str(refused_ready),'--duration','.2'],
            cwd=working,env=environment,capture_output=True,text=True,timeout=5)
        self.assertNotEqual(failed.returncode,0)
        self.assertIn('checksum',failed.stderr)
        self.assertFalse(refused_ready.exists())

    def test_lab_option_refuses_evaluator_without_lab_receipt(self):
        output = self.root/'ordinary-evaluator.zip'
        package(self.export,output)
        with zipfile.ZipFile(output) as archive:
            archive.extractall(self.root/'ordinary-extraction')
        folder = self.root/'ordinary-extraction/CyberSand-Web-compat'
        ready = self.root/'not-started.json'
        failed = subprocess.run([sys.executable,'-E','-s',str(folder/'serve_web.py'),'--ux-lab',
            '--port','0','--ready-file',str(ready),'--duration','.2'],
            cwd=self.root,capture_output=True,text=True,timeout=5)
        self.assertNotEqual(failed.returncode,0)
        self.assertIn('no verified Web UX laboratory',failed.stderr)
        self.assertFalse(ready.exists())

    def test_fresh_extracted_python_preview_has_no_checkout_fallback(self):
        self.add_shell()
        output = self.root/'evaluator.zip'
        receipt = package(self.export,output)
        extracted = self.root/'fresh-extraction'
        with zipfile.ZipFile(output) as archive: archive.extractall(extracted)
        folder = extracted/'CyberSand-Web-compat'
        # Withhold the original export; ignore Python environment/user-site.
        self.export.rename(self.root/'withheld-original-export')
        working = self.root/'unrelated-working-directory'; working.mkdir()
        environment = {key:value for key,value in os.environ.items() if not key.startswith('PYTHON')}
        for attempt in range(2):
            ready = self.root/f'preview-ready-{attempt}.json'
            command = [sys.executable,'-E','-s',str(folder/'serve_web.py'),'--port','0',
                       '--ready-file',str(ready),'--duration','10']
            child = subprocess.Popen(command,cwd=working,env=environment,
                                     stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
            try:
                until = time.monotonic()+10
                while not ready.is_file() and child.poll() is None and time.monotonic()<until:
                    time.sleep(.02)
                self.assertTrue(ready.is_file(),'Extracted server failed: '+(child.stdout.read() if child.poll() is not None else 'startup deadline'))
                origin = json.loads(ready.read_text())['url']
                with urllib.request.urlopen(origin+'index.html',timeout=3) as response:
                    self.assertEqual(response.read(),(folder/'index.html').read_bytes())
                    self.assertEqual(response.headers['Cross-Origin-Embedder-Policy'],'require-corp')
                with urllib.request.urlopen(origin+'cybersand-browser.css?v=fixture',timeout=3) as response:
                    self.assertEqual(response.headers.get_content_type(),'text/css')
                    self.assertEqual(response.read(),(folder/'cybersand-browser.css').read_bytes())
            finally:
                if child.poll() is None: child.terminate()
                child.communicate(timeout=5)
            self.assertFalse((folder/'__pycache__').exists(),'Running the server must not mutate its sealed payload')
            self.assertEqual(verify_export(folder),receipt['build_info'])
        (folder/'payload_integrity.py').unlink()
        failed = subprocess.run([sys.executable,'-E','-s',str(folder/'serve_web.py'),'--port','0','--duration','.2'],
            cwd=working,env=environment,capture_output=True,text=True,timeout=5)
        self.assertNotEqual(failed.returncode,0,'The copied server unexpectedly found a verifier outside the extracted package')
        self.assertIn('payload_integrity',failed.stdout+failed.stderr)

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
