#!/usr/bin/env python3
"""Synthetic custody/control-flow tests; no Windows or GUI qualification credit."""
import copy
import hashlib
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


if __name__ == '__main__':
    unittest.main()
