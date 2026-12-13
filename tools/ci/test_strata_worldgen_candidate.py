"""Focused custody controls; synthetic fixtures are never application evidence."""
from __future__ import annotations

from copy import deepcopy
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

import strata_worldgen_candidate as candidate

SHARED = candidate.contracts(candidate.ROOT)


class CandidateTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name).resolve()
        self.original = self.root / 'examples/worldgen'
        self.staged = self.root / 'godot/authoring/worldgen'
        self.original.mkdir(parents=True)
        self.staged.mkdir(parents=True)
        self.names = ('gen007-deepworks.json', 'gen007-qualification.json', 'additional-recipe.json')
        for name in self.names:
            data = json.dumps({'synthetic_custody_fixture': name}).encode() + b'\n'
            (self.original / name).write_bytes(data)
            (self.staged / name).write_bytes(data)
        self.git('init', '-q')
        self.git('config', 'user.name', 'Synthetic custody control')
        self.git('config', 'user.email', 'custody-test@example.invalid')
        self.git('add', 'examples')
        self.git('commit', '-qm', 'Synthetic original recipe custody fixture')

    def git(self, *args):
        return subprocess.check_output(['git', '-C', str(self.root), *args],
                                       stderr=subprocess.PIPE, timeout=30).decode().strip()

    def test_complete_original_copies_are_bound_to_committed_source(self):
        profiles = candidate.generation_profiles(self.root, SHARED)
        self.assertEqual(set(profiles), {'godot/authoring/worldgen/' + name for name in self.names})
        for name in self.names:
            self.assertEqual(profiles['godot/authoring/worldgen/' + name],
                             {'source': 'examples/worldgen/' + name,
                              'sha256': SHARED.sha(self.original / name)})

    def test_missing_added_and_mutated_staged_recipes_refuse(self):
        path = self.staged / self.names[0]
        original = path.read_bytes()
        path.unlink()
        with self.assertRaisesRegex(RuntimeError, 'complete canonical'):
            candidate.generation_profiles(self.root, SHARED)
        path.write_bytes(original)
        extra = self.staged / 'unrecorded.json'
        extra.write_text('{}')
        with self.assertRaisesRegex(RuntimeError, 'complete canonical'):
            candidate.generation_profiles(self.root, SHARED)
        extra.unlink()
        path.write_text('{"changed":true}')
        with self.assertRaisesRegex(RuntimeError, 'differs from committed'):
            candidate.generation_profiles(self.root, SHARED)

    def test_mutating_both_copies_does_not_replace_git_authority(self):
        for path in (self.original / self.names[0], self.staged / self.names[0]):
            path.write_text('{"changed":true}')
        with self.assertRaisesRegex(RuntimeError, 'differs from committed'):
            candidate.generation_profiles(self.root, SHARED)

    def test_custody_fingerprint_covers_recipes_runtime_and_source(self):
        subject = object.__new__(candidate.CandidateCustody)
        subject.shared = SHARED
        value = {'source': {'source_commit': self.git('rev-parse', 'HEAD'),
                            'source_tree': self.git('rev-parse', 'HEAD^{tree}'),
                            'staged_generation_profiles': candidate.generation_profiles(self.root, SHARED),
                            'generated_metadata_sha256': {}},
                 'runtime': {'native_sha256': '1' * 64}}
        original = subject.fingerprint(value)
        changed = deepcopy(value)
        changed['source']['generated_metadata_sha256'] = {'generated.gd.uid': '2' * 64}
        self.assertEqual(subject.fingerprint(changed), original)
        for area, field, replacement in (
                ('source', 'source_commit', '0' * 40),
                ('source', 'source_tree', '0' * 40),
                ('source', 'staged_generation_profiles', {}),
                ('runtime', 'native_sha256', '2' * 64)):
            with self.subTest(area=area, field=field):
                changed = deepcopy(value)
                changed[area][field] = replacement
                self.assertNotEqual(subject.fingerprint(changed), original)

    def test_native_workflow_origin_is_independently_selected(self):
        source = self.git('rev-parse', 'HEAD')
        expected = {'GITHUB_REPOSITORY': 'techrote/cybersand', 'GITHUB_SHA': source,
                    'GITHUB_RUN_ID': '1234', 'GITHUB_RUN_ATTEMPT': '2'}
        manifest = {'workflow': expected}
        observed = candidate.producer_identity(manifest, source, expected, SHARED)
        self.assertEqual(observed, {'mode': 'same-workflow-run', **expected})
        for field, replacement in (('GITHUB_REPOSITORY', 'another/repository'),
                                   ('GITHUB_SHA', '0' * 40), ('GITHUB_RUN_ID', '5678'),
                                   ('GITHUB_RUN_ATTEMPT', '1')):
            with self.subTest(field=field), self.assertRaisesRegex(RuntimeError, 'selected workflow'):
                candidate.producer_identity({'workflow': dict(expected, **{field: replacement})},
                                            source, expected, SHARED)
        with self.assertRaisesRegex(RuntimeError, 'Incomplete expected'):
            candidate.producer_identity(manifest, source, {'GITHUB_ACTIONS': 'true'}, SHARED)
        local = candidate.producer_identity(manifest, source, {}, SHARED)
        self.assertEqual(local, {'mode': 'local-explicit-candidate', 'workflow_origin_verified': False})


if __name__ == '__main__':
    unittest.main()
