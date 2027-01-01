"""Run with python -m unittest tools.web.test_package_web."""
import hashlib
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
import zipfile

if not __package__:
    sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from tools.package_web import package, verify_package


def sha(data):
    return hashlib.sha256(data).hexdigest()


def fixture(root, profile):
    root.mkdir()
    files = {name: name.encode() for name in (
        'index.html', 'index.js', 'index.wasm', 'index.side.wasm', 'index.pck',
        'THIRD_PARTY_NOTICES.md', 'LICENSE_STATUS.md')}
    native = f'libcybersand_native.web.{"threads" if profile == "threaded" else "nothreads"}.wasm'
    files[native] = profile.encode()
    fields = dict(profile=profile, source_commit='a'*40, source_tree='b'*40, has_local_changes=False)
    inputs = {'project.godot': 'c'*64}
    inputs_sha = sha(json.dumps(inputs, separators=(',', ':')).encode())
    application = dict(fields, input_count=1, inputs=inputs, inputs_sha256=inputs_sha)
    info = dict(fields, rapier='disabled', application_inputs_sha256=inputs_sha,
                application_source_manifest='web-application-source.json',
                water_runtime=dict(profile=profile, source_commit=fields['source_commit'], artifact=native,
                                   sha256=sha(files[native]), size=len(files[native])))
    files['build-info.json'] = json.dumps(info).encode()
    files['web-application-source.json'] = json.dumps(application).encode()
    for name, data in files.items():
        (root / name).write_bytes(data)
    (root / 'SHA256SUMS').write_bytes(''.join(f'{sha(v)}  {k}\n' for k, v in files.items()).encode())
    return info


class TestPackage(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.export = self.root / 'static'
        self.info = fixture(self.export, 'compat')
        self.output = self.root / 'CyberSand preview.zip'
        self.manifest = self.output.with_suffix('.manifest.json')
        self.sums = self.output.with_suffix('.sha256')

    def test_repeat_in_separate_directories_after_mtime_change(self):
        first = package(self.export, self.output)
        for item in self.export.iterdir():
            os.utime(item, (1700000000, 1700000000))
        other = self.root / 'other' / self.output.name
        self.assertEqual(package(self.export, other), first)
        self.assertEqual(verify_package(self.output), first)
        for path in (self.output, self.manifest, self.sums):
            self.assertEqual(path.read_bytes(), (other.parent / path.name).read_bytes())
        with zipfile.ZipFile(self.output) as archive:
            self.assertTrue(all(item.date_time == (1980, 1, 1, 0, 0, 0) for item in archive.infolist()))
            self.assertEqual(archive.getinfo('CyberSand-Web-compat/open-cybersand.sh').external_attr >> 16, 0o100755)
            self.assertIn(b'COMPAT', archive.read('CyberSand-Web-compat/OWNER-TESTING.txt'))
            self.assertIn(b'Start-WebPreview.ps1', archive.read('CyberSand-Web-compat/Open CyberSand.cmd'))

    def test_threaded_receipt_and_evidence_must_identify_same_runtime(self):
        threaded = self.root / 'threaded'
        info = fixture(threaded, 'threaded')
        evidence = self.root / 'checks.json'
        evidence.write_text(json.dumps({'build_info': self.info}))
        with self.assertRaisesRegex(ValueError, 'evidence'):
            package(threaded, self.output, evidence)
        self.assertFalse(self.output.exists())
        evidence.write_text(json.dumps({'build_info': info, 'status': 'measured'}))
        package(threaded, self.output, evidence)
        receipt = verify_package(self.output)
        self.assertEqual(receipt['profile'], 'threaded')
        self.assertEqual(receipt['browser_evidence_status'], 'measured')
        self.assertEqual(receipt['build_info'], info)

    def test_reject_modified_archive_and_false_inventory_even_if_sidecars_recomputed(self):
        receipt = package(self.export, self.output)
        archive = self.output.read_bytes()
        self.output.write_bytes(archive + b'changed')
        with self.assertRaisesRegex(ValueError, 'checksum'):
            verify_package(self.output)
        self.output.write_bytes(archive)
        receipt['files']['index.pck']['sha256'] = '0'*64
        self.manifest.write_bytes(json.dumps(receipt).encode())
        self.sums.write_bytes(''.join(f'{sha(p.read_bytes())}  {p.name}\n'
                                      for p in (self.output, self.manifest)).encode())
        with self.assertRaisesRegex(ValueError, 'inventory'):
            verify_package(self.output)

    def test_reject_existing_receipt_and_modified_source(self):
        self.manifest.write_bytes(b'prior result')
        with self.assertRaisesRegex(ValueError, 'overwrite'):
            package(self.export, self.output)
        self.assertEqual(self.manifest.read_bytes(), b'prior result')
        (self.export / 'index.js').write_bytes(b'changed')
        with self.assertRaisesRegex(ValueError, 'checksum'):
            package(self.export, self.root / 'other.zip')


if __name__ == '__main__':
    unittest.main()
