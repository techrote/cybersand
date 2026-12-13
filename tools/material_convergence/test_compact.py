"""Synthetic layout/custody controls; no Godot or Windows execution is claimed."""
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile
import compact as subject


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


class Compact(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.source = 'a' * 40
        self.payload = {name: b'synthetic dependency\n' for name in subject.ROOT_FILES}
        self.payload.update({'source/' + name: b'synthetic committed source\r\n' for name in subject.SOURCE_FILES})
        self.payload.update({
            'source/' + subject.NATIVE: b'MZsynthetic-native-not-executed',
            'source/' + subject.RAPIER: b'MZsynthetic-rapier-not-executed',
            'source/godot/project.godot': b'synthetic project\n',
            'source/godot/scripts/botanical.gd': b'synthetic complete scene\n',
            'source/godot/.godot/.gdignore': b'\n',
            'source/materials/catalogue/catalogue.json': b'{}\n',
            'source/examples/worldgen/gen007-deepworks.json': b'{}\n',
            'source/examples/worldgen/gen007-qualification.json': b'{}\n',
            'source/native/src/world.cpp': b'synthetic native authority\n',
            'source/.git/objects/pack/history.pack': b'synthetic excluded history',
            'dependencies/cxx/bin/g++.exe': b'synthetic excluded compiler',
            'dependencies/git/cmd/git.exe': b'synthetic excluded git',
        })
        inputs = {}
        for name, raw in self.payload.items():
            if not name.startswith('source/') or name.startswith('source/.git/') or '/bin/' in name: continue
            key = name.removeprefix('source/')
            path = Path(key)
            if path.suffix in subject.pub.custody.TEXT_SUFFIXES or path.name in subject.pub.custody.TEXT_FILENAMES:
                raw = raw.replace(b'\r\n', b'\n')
            inputs[key] = digest(raw)
        self.identity = {'source_commit': self.source, 'source_tree': 'b' * 40,
                         'native_inputs': {'native/src/world.cpp': inputs['native/src/world.cpp']},
                         'execution_inputs': inputs}
        raw_native = self.payload['source/' + subject.NATIVE]
        self.candidate = {**self.identity, 'schema': 'cybersand.material-audition.candidate',
            'schema_version': 1, 'platform': 'windows', 'artifact': subject.NATIVE,
            'native_sha256': digest(raw_native), 'native_bytes': len(raw_native)}
        self.payload[subject.CANDIDATE] = subject.pub.custody.canonical(self.candidate)
        self.payload['qualification/candidate/' + Path(subject.NATIVE).name] = raw_native
        self.parent = {'source_commit': self.source, 'source_tree': 'b' * 40,
                       'native_sha256': digest(raw_native), 'files_sha256': {k: digest(v) for k, v in self.payload.items()}}
        self.archive = self.root / 'engineering.zip'
        self.write_archive()
        self.output = self.root / 'compact with spaces'

    def write_archive(self):
        with zipfile.ZipFile(self.archive, 'w') as zipped:
            for name, raw in self.payload.items(): zipped.writestr(name, raw)
            zipped.writestr(subject.pub.evaluator.MANIFEST, subject.pub.custody.canonical(self.parent))

    def build(self):
        with patch.object(subject.pub.custody, 'source_identity', return_value=self.identity):
            return subject.build(self.archive, subject.pub.custody.sha(self.archive),
                digest(subject.pub.custody.canonical(self.parent)), self.source, self.output)

    def reseal_local_manifest(self, value):
        value['files_sha256'] = subject.files(self.output)
        subject.pub.custody.write(self.output / subject.MANIFEST, value)

    def test_complete_raw_parent_and_source_are_preserved_without_development_payload(self):
        original = self.archive.read_bytes()
        value = self.build()
        self.assertEqual(original, self.archive.read_bytes())
        self.assertEqual(value, subject.verify(self.output, self.source))
        self.assertNotIn('dependencies/cxx/bin/g++.exe', value['files_sha256'])
        self.assertNotIn('source/.git/objects/pack/history.pack', value['files_sha256'])
        self.assertIn('godot/scripts/botanical.gd', value['files_sha256'])
        self.assertIn('examples/worldgen/gen007-deepworks.json', value['files_sha256'])
        self.assertEqual(self.payload[subject.CANDIDATE], (self.output / subject.CANDIDATE).read_bytes())
        self.assertEqual('BOTH_ACTUAL_WINDOWS_CONSUMERS_PENDING', value['execution_status'])
        self.assertTrue(value['engineering_package_required_for_qualification'])
        result = subject.seal(self.output, self.root / 'compact.zip')
        self.assertEqual(result, subject.verify_archive(self.root / 'compact.zip', result['archive_sha256'], self.source))

    def test_raw_failure_precedes_canonical_source_review(self):
        self.payload['source/godot/project.godot'] += b'changed'
        self.write_archive()
        with patch.object(subject.pub, 'verify_archive_source_inputs') as canonical:
            with self.assertRaisesRegex(ValueError, 'payload changed'): self.build()
        canonical.assert_not_called()
        self.assertFalse(self.output.exists())

    def test_resealed_raw_parent_cannot_change_canonical_source(self):
        key = 'source/godot/project.godot'
        self.payload[key] += b'changed source'
        self.parent['files_sha256'][key] = digest(self.payload[key])
        self.write_archive()
        with self.assertRaisesRegex(ValueError, 'source'): self.build()
        self.assertFalse(self.output.exists())

    def test_missing_non_application_parent_source_is_still_refused(self):
        key = 'source/native/src/world.cpp'
        del self.payload[key]
        del self.parent['files_sha256'][key]
        self.write_archive()
        with self.assertRaisesRegex(ValueError, 'source'): self.build()

    def test_resealed_compact_native_or_source_edit_is_refused(self):
        value = self.build()
        for name in (subject.NATIVE, 'godot/scripts/botanical.gd'):
            path = self.output / name
            before = path.read_bytes()
            path.write_bytes(before + b'changed')
            self.reseal_local_manifest(value)
            with self.assertRaisesRegex(ValueError, 'Raw parent member'): subject.verify(self.output)
            path.write_bytes(before)
        self.reseal_local_manifest(value)

    def test_added_development_payload_and_disposition_change_are_refused(self):
        value = self.build()
        added = self.output / 'extra.exe'
        added.write_bytes(b'unexpected')
        self.reseal_local_manifest(value)
        with self.assertRaisesRegex(ValueError, 'closure'): subject.verify(self.output)
        added.unlink()
        self.reseal_local_manifest(value)
        value['owner_acceptance'] = 'ACCEPTED'
        subject.pub.custody.write(self.output / subject.MANIFEST, value)
        with self.assertRaisesRegex(ValueError, 'disposition'): subject.verify(self.output)

    def test_dependency_omission_and_windows_aliases_are_refused(self):
        for name in (subject.NATIVE, 'examples/worldgen/gen007-deepworks.json', subject.VERIFIER):
            changed = deepcopy(self.parent['files_sha256'])
            del changed['source/' + name]
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, 'dependencies'): subject.layout(changed)
        for name in ('../a', 'source/NUL.txt', 'source/foo:bar', 'source/a/../b', 'source/trailing.', '.'):
            with self.subTest(name=name), self.assertRaises(ValueError): subject.safe_name(name)

    def test_shipped_launcher_has_absolute_script_and_source_bound_probe(self):
        launcher = subject.launcher(self.source).decode()
        self.assertIn('-ExpectedSource ' + self.source, launcher)
        self.assertIn('-File "%~dp0tools\\material_convergence\\compact_owner.ps1"', launcher)
        self.assertIn('--qualification', launcher)
        self.assertNotIn('python', launcher.lower())


if __name__ == '__main__': unittest.main()
