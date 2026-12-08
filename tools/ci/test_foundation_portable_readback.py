#!/usr/bin/env python3
"""Synthetic custody/control-flow tests; no Windows or GUI qualification credit."""
import copy
import hashlib
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile
import foundation_portable_readback as readback


class ColdReadbackControls(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.source, self.tree = '1' * 40, '2' * 40
        self.version = '4.7.stable.official.5b4e0cb0f'
        names = {readback.GUI, readback.CONSOLE, 'native-input-custody.json',
                 'godot/project.godot', 'godot/addons/native.dll', 'godot/addons/rapier.dll'}
        names.update(row[2] for row in readback.POPULATION)
        payload = {name: ('synthetic nonexecutable ' + name).encode() for name in names}
        inventory = {name: hashlib.sha256(raw).hexdigest() for name, raw in payload.items()}
        self.manifest = {'delivery_profile': 'cumulative-mechanical', 'primary_launcher': readback.PRIMARY,
            'primary_scene': 'res://main.tscn', 'files_sha256': inventory,
            'engine': {'version': self.version, 'runtime_sha256': inventory[readback.GUI],
                       'console_sha256': inventory[readback.CONSOLE]},
            'runtime': {'native': {'runtime_path': 'addons/native.dll',
                                  'manifest': {'source_commit': self.source, 'source_tree': self.tree}},
                        'rapier': {'runtime_path': 'addons/rapier.dll'}}}
        self.archive = self.root / 'fixture.zip'
        with zipfile.ZipFile(self.archive, 'w') as bundle:
            for name, raw in payload.items(): bundle.writestr(name, raw)
            for name in readback.artifact.METADATA: bundle.writestr(name, 'synthetic sealed metadata')
        self.output = self.root / 'evidence'
        self.output.mkdir()
        self.result = {'paths': []}
        self.invocations = []

    def process(self, root, cwd, gui, scene, evidence, **kwargs):
        label, env = kwargs['label'], kwargs['environment']
        self.invocations.append((root, cwd, scene, kwargs))
        self.assertEqual(kwargs['timeout'], 90)
        self.assertFalse((root / 'godot/.godot').exists())
        self.assertNotIn('CYBERSAND_WORKBENCH_EMPTY_EFFECTS', env)
        self.assertEqual(env['CYBERSAND_LAUNCH_QUIT_AFTER_READY'], '0')
        self.assertEqual(list(Path(env['APPDATA']).iterdir()), [])
        self.assertEqual(list(Path(env['LOCALAPPDATA']).iterdir()), [])
        profile_keys = ('APPDATA', 'LOCALAPPDATA', 'USERPROFILE', 'HOME',
                        'XDG_CONFIG_HOME', 'XDG_CACHE_HOME', 'XDG_DATA_HOME')
        self.assertEqual(len({env[key] for key in profile_keys}), 7)
        self.assertTrue(all(list(Path(env[key]).iterdir()) == [] for key in profile_keys))
        self.assertFalse(cwd.is_relative_to(root))
        phases = [{'phase': 'first_render_submission', 'elapsed_msec': 10826},
                  {'phase': 'first_render_return', 'elapsed_msec': 11826}]
        (evidence / (label + '.log')).write_text(''.join('WORKBENCH_LAUNCH_PROGRESS ' + json.dumps(row) + '\n' for row in phases))
        return {'ok': True, 'joined': True, 'returncode': 0, 'timed_out': False,
                'ready_report': {'ok': True}, 'timeout_seconds': 90, 'pid': 42,
                'wm_close': [{'pid': 43, 'message': 'WM_CLOSE'}]}

    def execute(self, callback=None):
        with patch.object(readback.window_close, 'run', side_effect=callback or self.process), \
                patch.dict(os.environ, {'CYBERSAND_WORKBENCH_EMPTY_EFFECTS': '1'}):
            readback.execute_paths(self.archive, self.manifest, self.output, self.root / 'extract',
                                   self.source, self.result, lambda: None)
        return self.result

    def test_each_original_entry_is_cold_isolated_and_bounded(self):
        result = self.execute()
        self.assertTrue(result['ok'])
        self.assertEqual(len(self.invocations), 3)
        self.assertEqual(len({row[0] for row in self.invocations}), 3)
        self.assertNotIn(' ', str(self.invocations[0][0]))
        self.assertIn(' ', str(self.invocations[1][0]))
        self.assertEqual(self.invocations[2][2], 'res://rapier_synthesis.tscn')
        self.assertTrue(all(row['post_integrity'] for row in result['paths']))

    def test_failed_short_path_is_preserved_while_other_paths_execute(self):
        def run(*args, **kwargs):
            result = self.process(*args, **kwargs)
            if kwargs['label'] == 'short-workbench':
                result.update(ok=False, timed_out=True, forced_cleanup=True, returncode=1, wm_close=[])
                log = args[4] / (kwargs['label'] + '.log')
                log.write_text(log.read_text().splitlines()[0] + '\n')
            return result
        result = self.execute(run)
        self.assertFalse(result['ok'])
        self.assertEqual(len(self.invocations), 3)
        self.assertEqual([row['ok'] for row in result['paths']], [False, True, True])
        failed = result['paths'][0]
        self.assertTrue(failed['process']['timed_out'])
        self.assertEqual(failed['startup']['last_phase'], 'first_render_submission')
        self.assertFalse(failed['startup']['first_render_returned'])

    def test_ready_without_returned_draw_cannot_qualify_workbench(self):
        def run(*args, **kwargs):
            result = self.process(*args, **kwargs)
            log = args[4] / (kwargs['label'] + '.log')
            log.write_text(log.read_text().splitlines()[0] + '\n')
            return result
        result = self.execute(run)
        self.assertFalse(result['ok'])
        self.assertEqual([row['ok'] for row in result['paths']], [False, False, True])

    def test_forced_cleanup_cannot_claim_natural_success(self):
        def run(*args, **kwargs):
            result = self.process(*args, **kwargs)
            result['forced_cleanup'] = True
            return result
        self.assertFalse(self.execute(run)['ok'])

    def test_changed_immutable_payload_is_retained_as_failure(self):
        def run(root, *args, **kwargs):
            result = self.process(root, *args, **kwargs)
            (root / 'godot/project.godot').write_text('changed')
            return result
        result = self.execute(run)
        self.assertFalse(result['ok'])
        self.assertEqual(len(self.invocations), 3)
        self.assertTrue(all('immutable input changed' in row['errors'][0] for row in result['paths']))

    def test_historical_or_apparatus_scope_cannot_be_promoted(self):
        readback.verify_source_manifest(self.manifest, self.source, self.tree, self.version)
        for change in ('native_source', 'profile', 'engine'):
            manifest = copy.deepcopy(self.manifest)
            if change == 'native_source': manifest['runtime']['native']['manifest']['source_commit'] = '3' * 40
            if change == 'profile': manifest['delivery_profile'] = 'apparatus-only'
            if change == 'engine': manifest['engine']['runtime_sha256'] = '0' * 64
            with self.subTest(change=change), self.assertRaises(ValueError):
                readback.verify_source_manifest(manifest, self.source, self.tree, self.version)


class SelectedRuntimeInputs(unittest.TestCase):
    """Synthetic archive provenance; original native verification is mandatory."""
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.source, self.tree, self.build = '1' * 40, '2' * 40, '3' * 40
        self.version = '4.7.stable.official.5b4e0cb0f'
        self.native = {'source_commit': self.build, 'source_tree': '4' * 40,
                       'artifact': 'cybersand_native.windows.x86_64.dll'}
        self.native_raw = json.dumps(self.native).encode()
        self.inputs_raw = b'{"synthetic": "input custody"}'
        self.library = b'synthetic nonexecutable library'
        stream = io.BytesIO()
        with zipfile.ZipFile(stream, 'w') as archive:
            archive.writestr('native-candidate.json', self.native_raw)
            archive.writestr('native-input-custody.json', self.inputs_raw)
            archive.writestr(self.native['artifact'], self.library)
        self.original = stream.getvalue()
        self.row = {'run_id': 42, 'artifact_id': 47, 'artifact_name': 'cumulative-runtime-native-windows-42-1',
                    'source': self.build, 'zip_sha256': hashlib.sha256(self.original).hexdigest(),
                    'manifest_member': 'native-candidate.json'}
        self.backend_source = '6' * 40
        self.backend_library = b'synthetic nonexecutable Rapier library'
        self.backend_name = Path(readback.runtime_publication.RUNTIMES['backend']['windows']).name
        self.backend_inputs = {'original-backend-input': 'd' * 64}
        self.backend = {'source_sha': self.backend_source, 'source_tree': '7' * 40,
                        'godot_sha256': 'b' * 64,
                        'artifacts': {self.backend_name: hashlib.sha256(self.backend_library).hexdigest()}}
        self.backend_raw = json.dumps(self.backend).encode()
        stream = io.BytesIO()
        with zipfile.ZipFile(stream, 'w') as archive:
            archive.writestr('backend/rapier-build.json', self.backend_raw)
            archive.writestr('backend/' + self.backend_name, self.backend_library)
        self.backend_original = stream.getvalue()
        self.backend_row = {'run_id': 43, 'artifact_id': 48, 'artifact_name': 'rapier-production-backend-windows-43-1',
            'source': self.backend_source, 'zip_sha256': hashlib.sha256(self.backend_original).hexdigest(),
            'manifest_member': 'backend/rapier-build.json'}
        selection = {'schema': 'cybersand.rapier-production.runtime-selection.v1',
                     'disposition': 'Draft/HOLD', 'owner_physical_acceptance': False,
                     'platforms': {'windows': {'native': self.row, 'backend': self.backend_row}}}
        self.selection = json.dumps(selection).encode()
        path = self.root / readback.SELECTION_PATH
        path.parent.mkdir(parents=True)
        path.write_bytes(self.selection)
        inventory = {readback.GUI: 'a' * 64, readback.CONSOLE: 'b' * 64,
                     'native-input-custody.json': hashlib.sha256(self.inputs_raw).hexdigest()}
        inventory.update({row[2]: 'c' * 64 for row in readback.POPULATION})
        self.manifest = {'delivery_profile': 'cumulative-mechanical', 'primary_launcher': readback.PRIMARY,
            'primary_scene': 'res://main.tscn', 'files_sha256': inventory,
            'engine': {'version': self.version, 'runtime_sha256': inventory[readback.GUI],
                       'console_sha256': inventory[readback.CONSOLE]},
            'runtime': {'native': {'manifest': self.native,
                'manifest_sha256': hashlib.sha256(self.native_raw).hexdigest(),
                'runtime_sha256': hashlib.sha256(self.library).hexdigest()},
                'rapier': {'manifest': self.backend, 'backend_input_sha256': self.backend_inputs,
                    'manifest_sha256': hashlib.sha256(self.backend_raw).hexdigest(),
                    'backend_build_source': self.backend_source, 'backend_build_tree': self.backend['source_tree'],
                    'runtime_path': readback.runtime_publication.RUNTIMES['backend']['windows'].removeprefix('godot/'),
                    'runtime_sha256': hashlib.sha256(self.backend_library).hexdigest(),
                    'runtime_size': len(self.backend_library)}}}
        self.metadata = {'id': 47, 'name': self.row['artifact_name'], 'expired': False,
            'digest': 'sha256:' + self.row['zip_sha256'], 'size_in_bytes': len(self.original),
            'workflow_run': {'id': 42, 'head_sha': self.build}}
        self.backend_metadata = {'id': 48, 'name': self.backend_row['artifact_name'], 'expired': False,
            'digest': 'sha256:' + self.backend_row['zip_sha256'], 'size_in_bytes': len(self.backend_original),
            'workflow_run': {'id': 43, 'head_sha': self.backend_source}}
        self.calls = []
        self.output = self.root / 'evidence'
        self.output.mkdir()

    def json(self, path):
        self.calls.append(path)
        self.assertIn(path, ['/repos/techrote/cybersand/actions/artifacts/47',
                             '/repos/techrote/cybersand/actions/artifacts/48'])
        return self.backend_metadata if path.endswith('/48') else self.metadata

    def request(self, path, *, limit):
        self.calls.append(path)
        self.assertIn(path, ['/repos/techrote/cybersand/actions/artifacts/47/zip',
                             '/repos/techrote/cybersand/actions/artifacts/48/zip'])
        return self.backend_original if path.endswith('/48/zip') else self.original

    def full_inputs(self, root, inputs, manifest, platform):
        self.assertEqual(root, self.root)
        self.assertEqual(platform, 'windows')
        self.assertEqual(inputs.read_bytes(), self.inputs_raw)
        self.assertEqual(manifest.read_bytes(), self.native_raw)
        return {'candidate_source': self.source, 'candidate_tree': self.tree,
                'native_sha256': hashlib.sha256(self.library).hexdigest(), 'ok': True}

    def full_backend_inputs(self, root, record, inputs, platform):
        self.assertEqual((root, record, inputs, platform),
                         (self.root, self.backend, self.backend_inputs, 'windows'))
        return self.backend_source

    def verify(self, verifier=None, backend_verifier=None):
        with patch.object(readback.admission, 'git', side_effect=lambda root, *args:
                self.tree if args[-1] == 'HEAD^{tree}' else self.source), \
                patch.object(readback.admission, 'blob', return_value=self.selection), \
                patch.object(readback.native_input_custody, 'verify', side_effect=verifier or self.full_inputs) as original, \
                patch.object(readback.runtime_publication, 'verify_backend_record',
                    side_effect=backend_verifier or self.full_backend_inputs) as original_backend:
            result = readback.verify_selected_manifest(self.root, self.manifest, self.source, self.tree,
                self.version, self.output, self)
            original.assert_called_once()
            original_backend.assert_called_once()
            return result

    def test_explicit_selection_authenticates_original_bytes_and_requires_full_input_verifier(self):
        with self.assertRaisesRegex(ValueError, 'Native build must match'):
            readback.verify_source_manifest(self.manifest, self.source, self.tree, self.version)
        result = self.verify()
        self.assertTrue(result['ok'])
        self.assertFalse(result['fresh_source_build'])
        self.assertEqual(result['selected_native'], self.row)
        self.assertEqual(result['backend_input_custody']['selected_backend'], self.backend_row)
        self.assertEqual(len(self.calls), 4)

    def test_uncommitted_selection_is_refused_before_network(self):
        (self.root / readback.SELECTION_PATH).write_bytes(self.selection + b' ')
        with self.assertRaisesRegex(ValueError, 'uncommitted'):
            self.verify()
        self.assertEqual(self.calls, [])

    def test_delivered_build_cannot_substitute_for_selected_original(self):
        self.manifest['runtime']['native']['manifest']['source_commit'] = '5' * 40
        with self.assertRaisesRegex(ValueError, 'committed selection'):
            self.verify()
        self.assertEqual(self.calls, [])

    def test_forged_archive_metadata_or_delivered_records_are_refused(self):
        self.metadata['workflow_run']['head_sha'] = '5' * 40
        with self.assertRaisesRegex(ValueError, 'metadata differs'):
            self.verify()
        self.assertEqual(len(self.calls), 1)

    def test_changed_delivered_native_input_record_is_refused(self):
        self.manifest['files_sha256']['native-input-custody.json'] = '0' * 64
        with self.assertRaisesRegex(ValueError, 'native records differ'):
            self.verify()

    def test_native_compiled_input_failure_is_not_converted_to_selected_success(self):
        def fail(*args):
            raise ValueError('Complete native/build input inventory mismatch')
        with self.assertRaisesRegex(ValueError, 'Complete native/build input inventory mismatch'):
            self.verify(fail)

    def test_delivered_runtime_must_equal_verified_original_bytes(self):
        self.manifest['runtime']['native']['runtime_sha256'] = '0' * 64
        with self.assertRaisesRegex(ValueError, 'native bytes differ'):
            self.verify()

    def test_backend_selected_source_substitution_is_refused(self):
        self.manifest['runtime']['rapier']['backend_build_source'] = '8' * 40
        with self.assertRaisesRegex(ValueError, 'backend build differs from committed selection'):
            self.verify()
        self.assertEqual(len(self.calls), 2)

    def test_backend_archive_identity_is_independently_required(self):
        self.backend_metadata['id'] = 49
        with self.assertRaisesRegex(ValueError, 'metadata differs'):
            self.verify()
        self.assertEqual(len(self.calls), 3)

    def test_backend_manifest_must_equal_original_selected_member(self):
        self.manifest['runtime']['rapier']['manifest_sha256'] = '0' * 64
        with self.assertRaisesRegex(ValueError, 'backend record differs'):
            self.verify()

    def test_backend_compiled_input_failure_cannot_become_selected_success(self):
        def fail(*args):
            raise ValueError('Backend source input coverage or hashes differ')
        with self.assertRaisesRegex(ValueError, 'Backend source input coverage or hashes differ'):
            self.verify(backend_verifier=fail)

    def test_backend_engine_must_equal_delivered_engine(self):
        self.manifest['engine']['console_sha256'] = self.manifest['files_sha256'][readback.CONSOLE] = '0' * 64
        with self.assertRaisesRegex(ValueError, 'backend bytes or engine differ'):
            self.verify()



if __name__ == '__main__':
    unittest.main()
