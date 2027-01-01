"""Run with python -m unittest tools.web.test_pair_windows."""
import json
from pathlib import Path
import sys
import tempfile
import unittest
import zipfile

if not __package__:
    sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from tools.package_web import package
from tools.web.pair_windows import pair
from tools.web.test_package_web import fixture, sha

COMMIT = 'a' * 40


class PairWindows(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.output = self.root / 'first' / 'CyberSand Windows.zip'

    def seal(self, name, profile=None, **fields):
        raw = self.root / name
        fixture(raw, profile or name)
        for key in ('build-info.json', 'web-application-source.json'):
            data = json.loads((raw / key).read_bytes())
            data.update(fields)
            if 'water_runtime' in data:
                data['water_runtime']['source_commit'] = data['source_commit']
            (raw / key).write_bytes(json.dumps(data).encode())
        (raw / 'SHA256SUMS').write_bytes(''.join(
            f'{sha(p.read_bytes())}  {p.name}\n' for p in raw.iterdir() if p.name != 'SHA256SUMS').encode())
        archive = self.root / f'CyberSand-Web-{name}.zip'
        package(raw, archive)
        return archive

    def test_repeatable_pair_preserves_profiles_and_receipts(self):
        sources = [self.seal('compat'), self.seal('threaded')]
        result = pair(self.root, self.output, COMMIT)
        repeat = self.root / 'second' / self.output.name
        self.assertEqual(pair(self.root, repeat, COMMIT), result)
        for path in self.output.parent.iterdir():
            self.assertEqual(path.read_bytes(), (repeat.parent / path.name).read_bytes())
        manifest = self.output.with_suffix('.manifest.json')
        self.assertEqual(json.loads(manifest.read_bytes()), result)
        self.assertEqual(result['sha256'], sha(self.output.read_bytes()))
        self.assertEqual(self.output.with_suffix('.sha256').read_bytes(), ''.join(
            f'{sha(p.read_bytes())}  {p.name}\n' for p in (self.output, manifest)).encode())
        with zipfile.ZipFile(self.output) as archive:
            prefix = 'CyberSand-Web/'
            self.assertEqual(archive.namelist(), sorted(prefix + name for name in result['files']))
            read = lambda name: archive.read(prefix + name)
            self.assertIn(COMMIT.encode(), read('START-HERE.txt'))
            self.assertNotIn(b'@SOURCE@', read('START-HERE.txt'))
            self.assertEqual(json.loads(read('manifest.json'))['source_tree'], 'b' * 40)
            self.assertEqual(read('SHA256SUMS.txt'), ''.join(
                f'{sha(read(name))}  {name}\n' for name in sorted(result['files'])
                if name != 'SHA256SUMS.txt').encode())
            for source in sources:
                self.assertIn((source.stem + '\\Open CyberSand.cmd').encode(), read('Open CyberSand.cmd'))
                with zipfile.ZipFile(source) as original:
                    for entry in original.infolist():
                        self.assertEqual(read(entry.filename), original.read(entry))
                        self.assertEqual(archive.getinfo(prefix + entry.filename).external_attr, entry.external_attr)
                receipt = source.with_suffix('.manifest.json')
                self.assertEqual(read('Receipts/' + receipt.name), receipt.read_bytes())

    def test_dirty_or_missing_clean_declaration(self):
        self.seal('compat', has_local_changes=True)
        self.seal('threaded')
        with self.assertRaisesRegex(ValueError, 'clean build'):
            pair(self.root, self.output, COMMIT)
        self.assertFalse(self.output.exists())

    def test_mixed_tree(self):
        self.seal('compat')
        self.seal('threaded', source_tree='d' * 40)
        with self.assertRaisesRegex(ValueError, 'trees differ'):
            pair(self.root, self.output, COMMIT)

    def test_mixed_commit_and_invalid_requested_source(self):
        self.seal('compat')
        self.seal('threaded', source_commit='f' * 40)
        for source in (COMMIT, 'f' * 40, 'a' * 7, 'z' * 40):
            with self.subTest(source=source), self.assertRaises(ValueError):
                pair(self.root, self.output, source)

    def test_wrong_profile_with_valid_receipts(self):
        self.seal('compat')
        self.seal('threaded', profile='compat')
        with self.assertRaisesRegex(ValueError, 'Wrong profile'):
            pair(self.root, self.output, COMMIT)

    def test_reject_modified_input_and_preserve_prior_output(self):
        self.seal('compat')
        source = self.seal('threaded')
        source.write_bytes(source.read_bytes() + b'corrupt')
        with self.assertRaisesRegex(ValueError, 'checksum'):
            pair(self.root, self.output, COMMIT)
        self.assertFalse(self.output.exists())
        self.output.parent.mkdir(exist_ok=True)
        receipt = self.output.with_suffix('.sha256')
        receipt.write_bytes(b'previous')
        with self.assertRaisesRegex(ValueError, 'overwrite'):
            pair(self.root, self.output, COMMIT)
        self.assertEqual(receipt.read_bytes(), b'previous')


if __name__ == '__main__':
    unittest.main()
