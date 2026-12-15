"""Sealed static staging regression; no browser or deployed site required."""
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
import zipfile

from hosting.stage_web_cumulative import stage

class CumulativeStaticStagingTest(unittest.TestCase):
    def fixture(self, root, profile):
        commit, tree = 'a' * 40, 'b' * 40
        identity = {'source_commit': commit, 'source_tree': tree,
                    'profile': profile, 'has_local_changes': False}
        files = {'build-info.json': json.dumps(identity).encode(), 'index.html': b'fixture'}
        files['SHA256SUMS'] = ''.join(
            hashlib.sha256(data).hexdigest() + '  ' + name + '\n'
            for name, data in files.items()).encode()
        basename = 'CyberSand-Web-' + profile
        archive = root / (basename + '.zip')
        with zipfile.ZipFile(archive, 'w') as z:
            for name, data in files.items():
                z.writestr(basename + '/' + name, data)
        manifest = {'sha256': hashlib.sha256(archive.read_bytes()).hexdigest(),
                    'bytes': archive.stat().st_size, 'profile': profile,
                    'source_commit': commit, 'build_info': identity}
        (root / (basename + '.manifest.json')).write_text(json.dumps(manifest))
        return commit, tree, archive

    def test_source_tree_and_reproducibility(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for profile in ('compat', 'threaded'):
                commit, tree, archive = self.fixture(root, profile)
                left, right = root / 'left', root / 'right'
                left.mkdir(exist_ok=True)
                right.mkdir(exist_ok=True)
                a = stage(root, left, commit, tree, profile)
                b = stage(root, right, commit, tree, profile)
                self.assertEqual(a, b)
                self.assertEqual(a['prefix'], ('cybersand' if profile == 'compat' else 'cybersand-threaded') + '/releases/' + commit + '/' + profile + '/')
                with self.assertRaises(ValueError):
                    stage(root, left, commit, 'c' * 40, profile)
                with archive.open('ab') as output:
                    output.write(b'damaged')
                with self.assertRaises(ValueError):
                    stage(root, left, commit, tree, profile)

if __name__ == '__main__':
    unittest.main()
