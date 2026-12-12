"""Candidate transport/admission controls, never application or compiler evidence."""
from __future__ import annotations

from copy import deepcopy
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

import palette_native_candidate as subject
import palette_qualification_contract as c
import native_candidate_identity as native


class CandidateTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        self.root = self.base / 'repo'
        self.root.mkdir()
        for name in (subject.AUTHORITY, 'tools/ci/native_candidate_identity.py',
                     'third_party/native-toolchain.lock.json'):
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(c.ROOT / name, path)
        for name in ('native/include/world.h', 'native/src/world.cpp', 'godot/native_extension/register_types.cpp'):
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text('// synthetic custody fixture, not a production build\n', encoding='utf-8')
        for filename in subject.NAMES.values():
            path = self.root / 'godot/addons/cybersand_native/bin' / filename
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text('version https://git-lfs.github.com/spec/v1\noid sha256:' + 'f' * 64 + '\nsize 123\n')
        self.provenance = self.root / 'godot/addons/cybersand_native/runtime-provenance.json'
        self.provenance.write_text('{"retained": "must remain untouched"}\n')
        self.git('init', '-q')
        self.git('config', 'user.email', 'custody-test@example.invalid')
        self.git('config', 'user.name', 'Synthetic custody control')
        self.git('add', '.')
        self.git('commit', '-qm', 'Synthetic palette candidate custody fixture')
        self.source, self.tree, self.inputs = native.source(self.root)
        self.origin = subject.origin('12345', 2)

    def git(self, *args):
        return subprocess.check_output(['git', '-C', str(self.root), *args], stderr=subprocess.PIPE,
                                       timeout=30).decode().strip()

    def candidate(self, platform_name):
        directory = self.base / platform_name
        directory.mkdir()
        name = subject.NAMES[platform_name]
        binary = directory / name
        binary.write_bytes((b'MZ' if platform_name == 'win32' else b'\x7fELF') + b'\0synthetic-test-only\0')
        target = 'windows' if platform_name == 'win32' else 'linux'
        manifest = {'schema': 'cybersand-mainline-native-candidate-v1',
            'source_commit': self.source, 'source_tree': self.tree, 'source_inputs': self.inputs,
            'target': target, 'artifact': 'godot/addons/cybersand_native/bin/' + name,
            'sha256': c.sha(binary), 'size': binary.stat().st_size, 'production_promotion': False,
            'toolchain_lock_sha256': c.sha(self.root / 'third_party/native-toolchain.lock.json'),
            'compiler': {'path': '/synthetic/compiler', 'version': '23.1.0' if platform_name == 'win32' else '13.3.0',
                         'sha256': '1' * 64},
            'godot_cpp': {'commit': '101ae38034304346a46ea9ea84ae156d3e860496',
                          'static_library': 'libgodot-cpp.' + target + '.template_debug.x86_64.a',
                          'static_library_sha256': '2' * 64},
            'workflow': {'GITHUB_REPOSITORY': 'techrote/cybersand', 'GITHUB_SHA': self.source,
                         'GITHUB_RUN_ID': '12345', 'GITHUB_RUN_ATTEMPT': '2'}}
        self.write_manifest(directory, manifest)
        if platform_name == 'win32':
            native.create(self.root, directory)
        return directory, manifest

    @staticmethod
    def write_manifest(directory, manifest):
        (directory / 'runtime-identity.json').write_text(json.dumps(manifest), encoding='utf-8')

    def verify(self, directory, platform_name='linux', origin=None):
        return subject.verify(self.root, directory, platform_name, self.source, self.tree, lambda: 30,
                              self.origin if origin is None else origin)

    def test_original_authority_verifies_both_platforms_and_exact_copies(self):
        for platform_name in ('linux', 'win32'):
            with self.subTest(platform=platform_name):
                directory, manifest = self.candidate(platform_name)
                observed, files = self.verify(directory, platform_name)
                self.assertEqual(observed, manifest)
                self.assertEqual(set(files), set(subject.paths(platform_name)))
                output = self.base / ('evidence-' + platform_name)
                output.mkdir()
                pointer_before = self.git('show', 'HEAD:' + manifest['artifact'])
                provenance_before = self.provenance.read_bytes()
                selection = subject.retain(self.root, directory, output, platform_name, self.source,
                                           self.tree, lambda: 30, self.origin)
                report = {'platform': platform_name, 'source_commit': self.source,
                          'source_tree': self.tree, 'native_candidate': selection}
                self.assertEqual(subject.readback(self.root, output, report, directory, lambda: 30, self.origin), manifest)
                self.assertEqual(c.sha(self.root / manifest['artifact']), manifest['sha256'])
                self.assertEqual(self.git('show', 'HEAD:' + manifest['artifact']), pointer_before)
                self.assertEqual(self.provenance.read_bytes(), provenance_before)

    def test_overlay_rejects_hardlinked_runtime(self):
        directory, manifest = self.candidate('linux')
        output = self.base / 'evidence'
        output.mkdir()
        installed = self.root / manifest['artifact']
        original = installed.read_bytes()
        linked = self.base / 'other-runtime'
        try:
            os.link(installed, linked)
        except OSError as error:
            self.skipTest('Hardlinks unavailable: ' + str(error))
        with self.assertRaisesRegex(ValueError, 'destination is aliased'):
            subject.retain(self.root, directory, output, 'linux', self.source,
                           self.tree, lambda: 30, self.origin)
        self.assertEqual(linked.read_bytes(), original)
        self.assertFalse((output / subject.DIRECTORY).exists())

    def test_overlay_rejects_linked_destination_parent(self):
        root = subject._checkout_root(self.root)
        parent = root / 'godot/addons/cybersand_native/bin'
        original = parent.with_name('real-bin')
        parent.rename(original)
        try:
            parent.symlink_to(original, target_is_directory=True)
        except OSError as error:
            original.rename(parent)
            self.skipTest('Directory symlinks unavailable: ' + str(error))
        try:
            with self.assertRaisesRegex(ValueError, 'destination is aliased'):
                subject._overlay_target(root, 'godot/addons/cybersand_native/bin/' + subject.NAMES['linux'],
                                        self.base, self.base / 'evidence')
        finally:
            parent.unlink()
            original.rename(parent)

    def test_overlay_refuses_overlapping_evidence(self):
        root = subject._checkout_root(self.root)
        directory, manifest = self.candidate('linux')
        with self.assertRaisesRegex(ValueError, 'overlaps'):
            subject._overlay_target(root, manifest['artifact'], directory, directory / subject.DIRECTORY)
        with self.assertRaisesRegex(ValueError, 'escaped checkout'):
            subject._overlay_target(root, '../outside.dll', directory, self.base / 'evidence')

    def test_wrong_source_tree_inputs_target_toolchain_and_artifact_refuse(self):
        directory, original = self.candidate('linux')
        variants = [('source_commit', '0' * 40), ('source_tree', '0' * 40),
                    ('source_inputs', {}), ('source_inputs', dict(self.inputs, extra='0' * 64)),
                    ('target', 'windows'), ('artifact', 'another.so'), ('sha256', '0' * 64),
                    ('size', original['size'] + 1), ('production_promotion', True),
                    ('toolchain_lock_sha256', '0' * 64),
                    ('compiler', dict(original['compiler'], version='unqualified')),
                    ('godot_cpp', dict(original['godot_cpp'], commit='0' * 40))]
        for key, value in variants:
            with self.subTest(field=key, value=value):
                changed = deepcopy(original)
                changed[key] = value
                self.write_manifest(directory, changed)
                with self.assertRaises((subprocess.CalledProcessError, ValueError)):
                    self.verify(directory)
        self.write_manifest(directory, original)

    def test_actual_binary_mutation_and_native_input_changes_refuse(self):
        directory, _ = self.candidate('linux')
        binary = directory / subject.NAMES['linux']
        original = binary.read_bytes()
        binary.write_bytes(original + b'changed')
        with self.assertRaisesRegex(ValueError, 'Original native candidate verifier refused'):
            self.verify(directory)
        binary.write_bytes(original)
        (self.root / 'native/src/world.cpp').write_text('// changed compiled input\n')
        with self.assertRaisesRegex(ValueError, 'Original native candidate verifier refused'):
            self.verify(directory)

    def test_windows_second_original_manifest_cannot_disagree(self):
        directory, _ = self.candidate('win32')
        path = directory / 'candidate-provenance.json'
        manifest = json.loads(path.read_text())
        manifest['build_commit'] = '0' * 40
        path.write_text(json.dumps(manifest))
        with self.assertRaisesRegex(ValueError, 'Original native candidate verifier refused'):
            self.verify(directory, 'win32')

    def test_wrong_independently_selected_source_tree_and_producer_refuse(self):
        directory, _ = self.candidate('linux')
        for source, tree in (('0' * 40, self.tree), (self.source, '0' * 40)):
            with self.subTest(source=source, tree=tree), self.assertRaisesRegex(ValueError, 'expected source/tree'):
                subject.verify(self.root, directory, 'linux', source, tree, lambda: 30, self.origin)
        for field, value in (('repository', 'another/repository'), ('run_id', '54321'), ('attempt', '1')):
            with self.subTest(field=field), self.assertRaisesRegex(ValueError, 'selected workflow run'):
                self.verify(directory, origin=dict(self.origin, **{field: value}))

    def test_retained_default_cannot_be_switched_by_report(self):
        report = {'platform': 'linux', 'source_commit': self.source, 'source_tree': self.tree}
        self.assertIsNone(subject.readback(self.root, self.base, report, None, lambda: 30))
        report['native_candidate'] = {'schema': 'palette-source-built-native-v1'}
        with self.assertRaisesRegex(ValueError, 'explicitly supplied'):
            subject.readback(self.root, self.base, report, None, lambda: 30)
        directory, _ = self.candidate('linux')
        with self.assertRaisesRegex(ValueError, 'selection or independent'):
            subject.readback(self.root, self.base, report, directory, lambda: 30, self.origin)

    def test_retained_copy_and_origin_cannot_change_at_readback(self):
        directory, _ = self.candidate('linux')
        output = self.base / 'evidence'
        output.mkdir()
        selection = subject.retain(self.root, directory, output, 'linux', self.source,
                                   self.tree, lambda: 30, self.origin)
        report = {'platform': 'linux', 'source_commit': self.source, 'source_tree': self.tree,
                  'native_candidate': selection}
        with self.assertRaisesRegex(ValueError, 'independent producer'):
            subject.readback(self.root, output, report, directory, lambda: 30)
        path = output / subject.DIRECTORY / subject.NAMES['linux']
        path.write_bytes(path.read_bytes() + b'changed')
        with self.assertRaisesRegex(ValueError, 'retained native binary/provenance'):
            subject.readback(self.root, output, report, directory, lambda: 30, self.origin)

    def test_candidate_plan_preserves_all_original_case_and_process_allowances(self):
        original = c.hosted_plan()['include']
        selected = c.hosted_plan(native_candidate=True)['include']
        self.assertEqual(sum(row['cases'] for row in selected), 20)
        self.assertEqual(len(selected), 6)
        for before, after in zip(original, selected):
            self.assertEqual(set(before), set(after))
            for key in before.keys() - {'job_minutes', 'metadata_steps', 'total_stage_minutes'}:
                self.assertEqual(before[key], after[key], key)
            self.assertEqual(after['metadata_steps'], before['metadata_steps'] + 1)
            self.assertEqual(after['total_stage_minutes'], before['total_stage_minutes'] + before['metadata_step_minutes'])
            self.assertLessEqual(after['job_minutes'], 360)
        original_reader, candidate_reader = c.reducer_budget(), c.reducer_budget(native_candidate=True)
        self.assertEqual(candidate_reader['readback_minutes'], original_reader['readback_minutes'])
        self.assertEqual(candidate_reader['total_stage_minutes'], original_reader['total_stage_minutes'] + 10)


if __name__ == '__main__':
    unittest.main()
