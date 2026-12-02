"""Adversarial checks of the new focused evidence and delivery boundaries."""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import tempfile
import subprocess
import sys
import types
import unittest
from unittest import mock
import zipfile

import package as evaluator
import request
import source_custody
import extracted
import launcher
from support import ROOT, digest, focused_driver
run_focus = focused_driver()


class FocusedEvidence(unittest.TestCase):
    def test_retained_inventory_names_conflicts_and_changed_bytes_stay_strict(self):
        name = next(iter(run_focus.CASES))
        with tempfile.TemporaryDirectory() as value:
            folder = Path(value)
            directory = folder / 'inventory' / name
            directory.mkdir(parents=True)
            path = directory / 'inventory-000-retained.bin'
            original = b'exact original inventory'
            path.write_bytes(original)
            receipt = {'retained': True, 'path': str(path), 'bytes': len(original),
                       'sha256': digest(path)}
            expected = run_focus.inventory_files(receipt, folder, name)
            unscoped = directory / 'unscoped-capture.png'
            unscoped.write_bytes(b'not an admitted retained capture')
            with self.assertRaisesRegex(Exception, 'Unexpected case inventory entry'):
                run_focus.inventory_files(receipt, folder, name)
            unscoped.unlink()
            with self.assertRaisesRegex(Exception, 'Conflicting retained raw evidence'):
                run_focus.inventory_files([receipt, {**receipt, 'sha256': '0' * 64}], folder, name)
            path.write_bytes(b'overwritten by another fixture')
            with self.assertRaisesRegex(Exception, 'Retained raw inventory differs'):
                run_focus.inventory_files(receipt, folder, name)
            path.write_bytes(original)
            self.assertEqual(run_focus.inventory_files(receipt, folder, name), expected)

    def test_separate_population_inventory_does_not_register_a_focus_profile(self):
        selection = {'population-water-3': 'objectshard-m4-dynamics-population-v1'}
        with tempfile.TemporaryDirectory() as value:
            folder = Path(value)
            with self.assertRaisesRegex(Exception, 'Unknown qualification selection'):
                run_focus.case_environment({}, folder, 'population-water-3', selection=selection)
            self.assertFalse((folder / 'inventory').exists())
            env = run_focus.inventory_environment({'existing': 'value'}, folder,
                                                  'population-water-3', selection=selection)
            self.assertEqual(env, {'existing': 'value', 'CYBERSAND_TEST_ARTIFACT_DIR':
                                  str(folder / 'inventory/population-water-3')})
            with self.assertRaisesRegex(Exception, 'Preserve previous case inventory'):
                run_focus.inventory_environment({}, folder, 'population-water-3', selection=selection)
            with self.assertRaisesRegex(Exception, 'Unknown focused inventory owner'):
                run_focus.inventory_environment({}, folder, 'population-water-6', selection=selection)

    def test_closure_recording_is_optional_and_legacy_default_is_preserved(self):
        self.assertEqual(launcher.recording_mode('admission-closure'), 'off')
        self.assertEqual(launcher.recording_mode('resilience'), 'on')
        for profile in ('admission-closure', 'resilience'):
            for selected in ('on', 'off'):
                self.assertEqual(launcher.recording_mode(profile, selected), selected)
        with self.assertRaisesRegex(Exception, 'Unknown owner recording'):
            launcher.recording_mode('admission-closure', 'unknown')

    def test_closure_startup_reads_actual_default_off_and_opt_in_state(self):
        manifest = {'source_commit': 'a' * 40,
                    'runtime': {'cybersand_runtime': {'sha256': 'n'}, 'rapier_runtime': {'sha256': 'r'}},
                    'engine': {'gui': {'sha256': 'e'}}}
        baseline = {'schema': 'objectshard-resilience-owner-start-v1', 'ready': True,
                    'source_commit': manifest['source_commit'], 'native_sha256': 'n',
                    'rapier_sha256': 'r', 'engine_sha256': 'e', 'paused': True}
        for scene in ('ordinary', 'structural_cut'):
            for recording in (False, True):
                ready = {**baseline, 'scene': scene, 'structural_enabled': scene != 'ordinary',
                         'gameplay_recording': recording,
                         'structural_recording': recording and scene != 'ordinary'}
                extracted.verify_closure_startup(ready, manifest, scene, recording)
                for key in ('structural_enabled', 'gameplay_recording', 'structural_recording'):
                    with self.assertRaisesRegex(Exception, 'Closure startup'):
                        extracted.verify_closure_startup({**ready, key: not ready[key]}, manifest, scene, recording)
                    missing = dict(ready)
                    del missing[key]
                    with self.assertRaisesRegex(Exception, 'Closure startup'):
                        extracted.verify_closure_startup(missing, manifest, scene, recording)

    def test_closure_inventory_cannot_be_replaced_by_a_partial_profile(self):
        self.assertEqual(run_focus.qualification_profile(run_focus.CASES), 'resilience')
        self.assertEqual(run_focus.qualification_profile(run_focus.ADMISSION_CASES), 'admission-save')
        self.assertEqual(run_focus.qualification_profile(run_focus.CLOSURE_CASES), 'admission-closure')
        self.assertEqual(run_focus.CLOSURE_CASES['test_object_shard_m4_admission_scenes'],
                         'objectshard-m4-admission-scenes-v1')
        self.assertEqual(run_focus.CLOSURE_CASES['test_object_shard_m4_reconstruction_refusal'],
                         'objectshard-m4-reconstruction-refusal-v1')
        incomplete = dict(run_focus.CLOSURE_CASES)
        incomplete.pop('test_object_shard_m4_acid_severance')
        with self.assertRaisesRegex(Exception, 'Unknown qualification selection'):
            run_focus.qualification_profile(incomplete)
        incomplete = dict(run_focus.CLOSURE_CASES)
        incomplete.pop('test_object_shard_m4_admission_scenes')
        with self.assertRaisesRegex(Exception, 'Unknown qualification selection'):
            run_focus.qualification_profile(incomplete)
        incomplete = dict(run_focus.CLOSURE_CASES)
        incomplete.pop('test_object_shard_m4_optional_diagnostics')
        with self.assertRaisesRegex(Exception, 'Unknown qualification selection'):
            run_focus.qualification_profile(incomplete)
        for name in ('test_object_shard_m4_fragment_reabsorption', 'test_object_shard_m4_capacity_recovery'):
            incomplete = dict(run_focus.CLOSURE_CASES)
            incomplete.pop(name)
            with self.assertRaisesRegex(Exception, 'Unknown qualification selection'):
                run_focus.qualification_profile(incomplete)
        self.assertEqual(run_focus.case_overrides(run_focus.CLOSURE_CASES, 'test_object_shard_m4_acid_severance'),
                         {'CYBERSAND_EXPECT_ACID_OWNERSHIP_CONTINUITY': '1'})
        self.assertNotEqual(run_focus.admission_scope(run_focus.CLOSURE_CASES),
                            run_focus.admission_scope(run_focus.CASES))

    def test_terminal_process_ownership_failure_never_writes_a_passing_focus_receipt(self):
        from process_owner import OwnershipFailure
        with tempfile.TemporaryDirectory() as value:
            output = Path(value) / 'evidence'
            identity = {'source_commit': 'a' * 40, 'source_tree': 'b' * 40}
            argv = ['run_focus', '--source', str(ROOT), '--runtime', value,
                    '--engine', str(Path(value) / 'godot'), '--output', str(output), '--admission-closure']
            with mock.patch.object(sys, 'argv', argv), \
                 mock.patch.object(run_focus, 'digest', return_value='engine'), \
                 mock.patch.object(run_focus, 'ENGINE_SHA256', {'linux': {'engine'}, 'windows': {'engine'}}), \
                 mock.patch.object(run_focus.common, 'admit_source', return_value=identity), \
                 mock.patch.object(run_focus.common, 'source_identity', return_value=identity), \
                 mock.patch.object(run_focus.common, 'install_runtime'), \
                 mock.patch.object(run_focus.common, 'observed_runtime', return_value={}), \
                 mock.patch.object(source_custody, 'canonicalize_checkout'), \
                 mock.patch.object(source_custody, 'verify', return_value={}), \
                 mock.patch.object(source_custody, 'prepare_imports'), \
                 mock.patch.object(source_custody, 'verify_import_settings'), \
                 mock.patch.object(run_focus, 'execute', side_effect=OwnershipFailure('owned child remains')):
                with self.assertRaises(OwnershipFailure): run_focus.main()
            result = json.loads((output / run_focus.RECORD).read_bytes())
            self.assertEqual(result['status'], 'failed')
            self.assertTrue(any('owned child remains' in error for error in result['failures']))

    def test_packager_and_retained_native_reader_do_not_share_module_names(self):
        # The actual hosted package failed here after all nine engine cases
        # passed: package imported our run_focus, then the frozen native reader
        # imported its own run_focus.validate_runtime from that cached module.
        code = ('import sys; from pathlib import Path; '
                'sys.path.insert(0,"tools/objectshard_resilience"); import package; '
                'sys.path.insert(0,"tools/pubpres_final_recovery"); import retained_runtime; '
                'import run_focus; '
                'assert Path(run_focus.__file__).resolve() == '
                'Path("tools/pubpres003/run_focus.py").resolve(); '
                'assert retained_runtime.exact_runtime is run_focus.validate_runtime; '
                'assert package.run_focus.__name__ == "_objectshard_resilience_focused_driver"; '
                'assert package.run_focus is not run_focus; '
                'import launcher; import extracted; '
                'assert launcher.evaluator.run_focus is package.run_focus; '
                'assert extracted.run_focus is package.run_focus; '
                'print("isolated package, owner, extracted and frozen native readers")')
        result = subprocess.run([sys.executable, '-B', '-c', code], cwd=ROOT,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                text=True, timeout=30)
        self.assertEqual(result.returncode, 0, result.stdout)

    def test_only_nonempty_unique_successful_semantic_receipts_admit(self):
        valid = {'schema': 'case-v1', 'checks': 3, 'failures': []}
        self.assertEqual(run_focus.receipt('engine startup\n' + json.dumps(valid), 'case-v1'), valid)
        for value in ({**valid, 'checks': 0}, {**valid, 'checks': True},
                      {**valid, 'failures': ['held']}, {**valid, 'failures': False},
                      {**valid, 'failures': None}):
            with self.subTest(value=value), self.assertRaises(Exception):
                run_focus.receipt(json.dumps(value), 'case-v1')
        for raw in ('', '{}', json.dumps(valid) + '\n' + json.dumps(valid)):
            with self.subTest(raw=raw), self.assertRaises(Exception):
                run_focus.receipt(raw, 'case-v1')

    def test_engine_failure_and_skip_cannot_be_counted_as_execution(self):
        for raw in ('ERROR: failed to load native library', 'SCRIPT ERROR: Parse Error',
                    'SKIP no runtime', 'test skipped because runtime unavailable'):
            self.assertIsNotNone(run_focus.ERROR.search(raw))
        self.assertIsNone(run_focus.ERROR.search('checks 3 failures 0'))

    def test_campaign_cannot_expand_to_acceptance_or_stale_runtime(self):
        original = json.loads((ROOT / request.REQUEST).read_bytes())
        self.assertEqual(request.validate(original), original)
        original = {key: value for key, value in original.items() if key != 'retained_runtime'}
        original.update(phase='build', runtime_source=None)
        self.assertEqual(request.validate(original), original)
        for key, value in [('runtime_publication', True), ('merge_authorized', True),
                           ('full_integrated_qualification', 'passed'), ('phase', 'publish'),
                           ('request_sequence', True), ('runtime_source', '7c247eb927c474c33d4fb7fd9e16697e3b959f67')]:
            with self.subTest(key=key), self.assertRaises(Exception):
                request.validate({**original, key: value})

    def test_witness_number_literals_and_reported_byte_identities_survive(self):
        folder = ROOT / 'docs/audits/objectshard-m4-resilience-001/witnesses'
        custody = json.loads((folder / 'custody.json').read_bytes())
        self.assertEqual(len(custody['records']), 2)
        expected = {'lava': (15780, '9383f0b6fbf36c1f7de28f27d77c31b3bd73dd721d5e2bafaf26b0605ce07d63'),
                    'water': (18522, 'cae6e2936babd43a98bc916f1e4a13d313db47cb4972db3cb98e00f1ad9985b5')}
        for record in custody['records']:
            data = (folder / record['file']).read_bytes()
            self.assertEqual((len(data), hashlib.sha256(data).hexdigest()), expected[record['name']])
            self.assertEqual(record['original_upload_sha256'], record['extracted_text_sha256'])
            self.assertIs(record['exact_replay_checkpoint'], False)
            json.loads(data)


class ExecutedSourceCustody(unittest.TestCase):
    def test_dirty_production_script_and_ignored_extension_cannot_borrow_clean_head(self):
        with tempfile.TemporaryDirectory() as value:
            root = Path(value)
            files = {'godot/scripts/object_shard_physics_bridge.gd': b'extends RefCounted\n',
                     'godot/tests/selected.gd': b'extends SceneTree\n',
                     'godot/addons/native/runtime.dll': b'committed native\n',
                     'godot/art.png': b'fixture asset',
                     'tools/probe.ps1': b'Write-Output "pinned"\n',
                     '.gitignore': b'godot/shadow.gdextension\n'}
            for name, raw in files.items():
                path = root / name; path.parent.mkdir(parents=True, exist_ok=True); path.write_bytes(raw)
            subprocess.run(['git', 'init', '-q', str(root)], check=True)
            subprocess.run(['git', '-C', str(root), 'add', '.'], check=True)
            subprocess.run(['git', '-C', str(root), '-c', 'user.name=Fixture', '-c', 'user.email=fixture@example.invalid',
                            'commit', '-qm', 'Exact executable inputs'], check=True)
            clean = source_custody.projection(root, {})
            identity = run_focus.common.source_identity(root)
            # HEAD, selected test and native bytes all remain identical. This
            # exact negative escaped the previous selected-script-only reader.
            production = root / 'godot/scripts/object_shard_physics_bridge.gd'
            production.write_bytes(files[str(production.relative_to(root))] + b'const DIRTY = true\n')
            self.assertEqual(run_focus.common.source_identity(root), identity)
            self.assertEqual((root / 'godot/tests/selected.gd').read_bytes(), files['godot/tests/selected.gd'])
            self.assertEqual((root / 'godot/addons/native/runtime.dll').read_bytes(), files['godot/addons/native/runtime.dll'])
            with self.assertRaisesRegex(Exception, 'Executed source differs'):
                source_custody.projection(root, {})
            production.write_bytes(files[str(production.relative_to(root))])
            shadow = root / 'godot/shadow.gdextension'; shadow.write_text('[libraries]\n')
            with self.assertRaisesRegex(Exception, 'Untracked executable/application'):
                source_custody.projection(root, {})
            shadow.unlink()
            (root / 'godot/scripts/object_shard_physics_bridge.gd.uid').write_text('uid://fixture\n')
            (root / 'godot/art.png.import').write_text('[remap]\n')
            (root / 'godot/.godot/imported').mkdir(parents=True)
            (root / 'godot/.godot/imported/derived.cache').write_bytes(b'derived')
            self.assertEqual(source_custody.projection(root, {}), clean)
            shell = root / 'tools/probe.ps1'
            shell.write_bytes(files['tools/probe.ps1'].replace(b'\n', b'\r\n'))
            with self.assertRaises(Exception): source_custody.projection(root, {})
            source_custody.canonicalize_checkout(root)
            self.assertEqual(shell.read_bytes(), files['tools/probe.ps1'])
            self.assertEqual(source_custody.projection(root, {}), clean)


class ArchiveCustody(unittest.TestCase):
    def test_closure_extraction_requires_all_independent_source_and_manifest_pins(self):
        record = {'qualification_profile': 'admission-closure', 'source_commit': 'a' * 40,
                  'source_tree': 'b' * 40}
        pins = {'source': 'a' * 40, 'tree': 'b' * 40, 'manifest': 'c' * 64}
        self.assertTrue(extracted.verify_external_identity(record, 'c' * 64, **pins)['complete_external_identity'])
        for name in pins:
            for invalid in (None, 'd' * len(pins[name])):
                with self.subTest(name=name, invalid=invalid), self.assertRaises(Exception):
                    extracted.verify_external_identity(record, 'c' * 64, **{**pins, name: invalid})

    def test_shipped_command_uses_unrelated_cwd_and_checks_failure_outcome(self):
        with tempfile.TemporaryDirectory() as value:
            root = Path(value); folder = root / 'Owner extraction with spaces'; folder.mkdir()
            working = root / 'Unrelated launch cwd'; working.mkdir()
            log = root / 'command.log'
            def execute(command, **kwargs):
                self.assertEqual(kwargs['cwd'], working)
                kwargs['stdout'].write(b'verified\n')
                return 0, False
            with mock.patch.object(run_focus, 'bounded_process', side_effect=execute):
                receipt = extracted.cmd(folder, 'Verify Evaluator.cmd', '--hosted-smoke', log, {},
                                        working_directory=working)
            self.assertEqual(receipt['working_directory'], str(working))
            with self.assertRaisesRegex(Exception, 'unrelated working directory'):
                extracted.cmd(folder, 'Verify Evaluator.cmd', '', root / 'forbidden.log', {}, working_directory=folder)

    def test_terminal_process_ownership_failure_never_writes_passing_extracted_receipt(self):
        from process_owner import OwnershipFailure
        with tempfile.TemporaryDirectory() as value:
            root = Path(value); output = root / 'evidence'
            argv = ['extracted', '--archive', str(root / 'archive.zip'), '--sha256', 'd' * 64,
                    '--installation', str(root / 'Owner extraction with spaces'), '--output', str(output)]
            with mock.patch.object(sys, 'argv', argv), \
                 mock.patch.object(extracted, 'os', types.SimpleNamespace(name='nt', environ={})), \
                 mock.patch.object(evaluator, 'extract', side_effect=OwnershipFailure('owned GUI remains')):
                with self.assertRaises(OwnershipFailure): extracted.main()
            result = json.loads((output / 'EXTRACTED-QUALIFICATION.json').read_bytes())
            self.assertEqual(result['status'], 'failed')
            self.assertTrue(any('owned GUI remains' in error for error in result['failures']))

    def test_integrity_negative_control_restores_payload_on_verifier_failure(self):
        from process_owner import OwnershipFailure
        with tempfile.TemporaryDirectory() as value:
            root = Path(value); folder = root / 'Owner extraction'; folder.mkdir()
            working = root / 'Unrelated cwd'; working.mkdir()
            target = folder / 'READ-ME.md'; target.write_bytes(b'Original owner guide.\n')
            before = target.read_bytes()
            with mock.patch.object(extracted, 'cmd', side_effect=OwnershipFailure('verifier process cleanup failed')):
                with self.assertRaises(OwnershipFailure):
                    extracted.integrity_failure_control(folder, root / 'negative.log', {}, working)
            self.assertEqual(target.read_bytes(), before)

    def rejected(self, names):
        with tempfile.TemporaryDirectory() as value:
            root = Path(value); archive = root / 'payload.zip'; destination = root / 'out'
            with zipfile.ZipFile(archive, 'x') as bundle:
                for name in names: bundle.writestr(name, b'payload')
            with self.assertRaises(Exception):
                evaluator.extract(archive, destination, digest(archive), verify_result=False)
            self.assertFalse(destination.exists(), 'Reject dangerous archive before creating output')

    def test_archive_rejects_escape_case_collisions_and_links(self):
        for names in (['../escape'], ['C:/absolute'], ['a/../../escape'], ['Foo', 'foo']):
            with self.subTest(names=names): self.rejected(names)
        linked = zipfile.ZipInfo('link')
        linked.create_system = 3; linked.external_attr = 0o120777 << 16
        self.rejected([linked])

    def test_archive_digest_and_fresh_output_are_mandatory(self):
        with tempfile.TemporaryDirectory() as value:
            root = Path(value); archive = root / 'payload.zip'; destination = root / 'out'
            with zipfile.ZipFile(archive, 'x') as bundle: bundle.writestr('file.txt', b'original')
            with self.assertRaises(Exception): evaluator.extract(archive, destination, '0' * 64, verify_result=False)
            self.assertFalse(destination.exists())
            evaluator.extract(archive, destination, digest(archive), verify_result=False)
            self.assertEqual((destination / 'file.txt').read_bytes(), b'original')
            with self.assertRaises(Exception): evaluator.extract(archive, destination, digest(archive), verify_result=False)

    def test_focus_manifest_cannot_inherit_owner_or_full_ci_credit(self):
        with tempfile.TemporaryDirectory() as value:
            folder = Path(value)
            record = {'schema': evaluator.SCHEMA, 'mission': evaluator.MISSION,
                      'physical_owner_evaluated': False, 'merge_authorized': False,
                      'objectshard_default_enabled': False,
                      'qualification_scope': 'focused resilience only; full admission deferred',
                      'source_commit': 'a' * 40, 'source_tree': 'b' * 40}
            def install(item):
                evaluator.write_json(folder / evaluator.MANIFEST, item)
                (folder / (evaluator.MANIFEST + '.sha256')).write_text(
                    digest(folder / evaluator.MANIFEST) + '  ' + evaluator.MANIFEST + '\n', encoding='ascii')
            install(record)
            self.assertEqual(evaluator.read_manifest(folder), record)
            for key, changed in [('physical_owner_evaluated', True), ('merge_authorized', True),
                                 ('objectshard_default_enabled', True), ('qualification_scope', 'full CI passed')]:
                install({**record, key: changed})
                with self.subTest(key=key), self.assertRaises(Exception): evaluator.read_manifest(folder)
            closure = {**record, 'mission': evaluator.CLOSURE_MISSION,
                       'qualification_profile': 'admission-closure', 'qualification_scope': evaluator.CLOSURE_SCOPE}
            install(closure)
            self.assertEqual(evaluator.read_manifest(folder), closure)
            for changed in ({key: value for key, value in closure.items() if key != 'qualification_profile'},
                            {**closure, 'qualification_profile': 'resilience'},
                            {**closure, 'qualification_scope': 'full CI passed'}):
                install(changed)
                with self.assertRaises(Exception): evaluator.read_manifest(folder)


if __name__ == '__main__': unittest.main()
