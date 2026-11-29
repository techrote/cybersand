"""Adversarial custody checks; these unit fixtures are not application evidence."""
from __future__ import annotations
import copy
import importlib.util
import json
import os
from pathlib import Path
import sys
import subprocess
import tempfile
import unittest
from unittest.mock import patch

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import common
import package
import run_m4
import extracted
import extracted_linker_audit


class M4GateTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.folder = self.root / 'execution'
        self.folder.mkdir()
        self.runtime = self.root / 'runtime'
        self.runtime.mkdir()
        self.identity = {'source_commit': 'a' * 40, 'source_tree': 'b' * 40}
        self.native = {'source_commit': 'c' * 40, 'runtime_sha256': 'd' * 64,
                       'source_inputs_sha256': {'native/src/world.cpp': 'e' * 64}}
        common.write_json(self.runtime / 'PUBPRES-RUNTIME.json', self.native)
        self.binding = {'kind': 'exact_native_inputs'}
        schemas = dict((*run_m4.inherited.FOCUSED, *run_m4.COMPOUND, *run_m4.CONTROLLED))
        schemas.update(m4_fresh_authored_reopen='objectshard-m4-fresh-authored-reopen-v1',
                       test_object_shard_m4_optional_diagnostics_cli='objectshard-m4-optional-diagnostics-v1')
        self.record = {'schema': 'objectshard-m4-workbench-qualification-v1', 'status': 'passed',
                       **self.identity, 'failures': [], 'render_requested': False,
                       'runtime': {'platform': 'win32', 'native_sha256': self.native['runtime_sha256'],
                                   'godot_version': package.base.GODOT_VERSION,
                                   'godot_sha256': package.base.GODOT_EXECUTABLE_SHA256[package.base.CONSOLE],
                                   'rapier_sha256': '9' * 64},
                       'native_source_inputs': self.native['source_inputs_sha256'], 'cases': [],
                       'executed_script_inputs': {},
                       'mainline_admission': {
                           'schema': 'objectshard-mainline-m4-native-admission-v1', 'source': self.identity,
                           'original_build_source': self.native['source_commit'],
                           'original_build_receipt_sha256': common.digest(self.runtime / 'PUBPRES-RUNTIME.json'),
                           'selectors': common.SELECTORS,
                           'native_input_binding': self.binding, 'physical_acceptance': 'HOLD'}}
        for name in ['m4_workbench_import', *schemas]:
            case = {'name': name, 'log': name + '.log', 'status': 'passed', 'returncode': 0,
                    'natural_completion': True, 'diagnostic_error': False, 'skip_messages': []}
            text = 'unit fixture: no engine execution claimed\n'
            if name in schemas:
                case['receipt'] = {'schema': schemas[name], 'checks': 1, 'failures': []}
                text += json.dumps(case['receipt']) + '\n'
            (self.folder / case['log']).write_text(text)
            case['log_sha256'] = common.digest(self.folder / case['log'])
            self.record['cases'].append(case)
        files = {'godot/tests/' + name + '.gd' for name in schemas if name.startswith('test_')
                 and name != 'test_object_shard_m4_optional_diagnostics_cli'}
        files.update(('godot/tests/fixtures/object_shard_m4_authored_reopen.gd',
                      'tools/objectshard/qualify_workbench.py', 'tools/objectshard_mainline/run_m4.py',
                      'tools/objectshard_mainline/common.py'))
        for name in files:
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text('unit source custody fixture: ' + name)
            self.record['executed_script_inputs'][name] = common.digest(path)
        self.addCleanup(patch.stopall)
        patch.object(common, 'git', return_value=(
            'version https://git-lfs.github.com/spec/v1\noid sha256:' + '9' * 64 + '\nsize 123\n').encode()).start()
        patch.object(common, 'source_identity', return_value=self.identity).start()
        patch.object(common, 'runtime_record', return_value=(self.native, {'application_binding': self.binding})).start()

    def verify(self):
        common.write_json(self.folder / 'qualification.json', self.record)
        return package.verify_m4_gate(self.folder, self.root, self.runtime)

    def case(self, name='test_object_shard_mainline_actor_publication'):
        return next(case for case in self.record['cases'] if case['name'] == name)

    def rewrite_log(self, case, text):
        path = self.folder / case['log']
        path.write_text(text)
        case['log_sha256'] = common.digest(path)

    def test_complete_source_bound_fixture_passes_reader(self):
        self.assertEqual(self.verify()['source_commit'], self.identity['source_commit'])

    def test_every_original_and_compound_case_is_required(self):
        original = copy.deepcopy(self.record['cases'])
        for name in ('test_object_shard_m4_live_stress', 'test_object_shard_m4_actor_clock',
                     'test_object_shard_mainline_actor_publication', 'test_object_shard_mainline_live_publication',
                     'test_object_shard_mainline_capacity', 'test_object_shard_mainline_controlled_boundary',
                     'test_object_shard_mainline_input_identity'):
            with self.subTest(missing=name):
                self.record['cases'] = [case for case in original if case['name'] != name]
                with self.assertRaisesRegex(ValueError, 'inventory'):
                    self.verify()
        self.record['cases'] = original

    def test_graphical_exception_does_not_relax_other_cases(self):
        self.record['render_requested'] = True
        self.record['cases'] = [case for case in self.record['cases'] if not case['name'].endswith('long_burn')]
        self.verify()
        self.record['cases'] = [case for case in self.record['cases'] if case['name'] != 'test_object_shard_m4_live_tools']
        with self.assertRaises(ValueError): self.verify()

    def test_source_runtime_and_build_admission_substitutions_refuse(self):
        baseline = copy.deepcopy(self.record)
        for mutate in (lambda r: r.update(source_commit='f'*40),
                       lambda r: r['runtime'].update(native_sha256='f'*64),
                       lambda r: r.update(native_source_inputs={}),
                       lambda r: r.pop('mainline_admission'),
                       lambda r: r['mainline_admission'].update(original_build_source='f'*40),
                       lambda r: r['mainline_admission'].update(original_build_receipt_sha256='f'*64),
                       lambda r: r['mainline_admission'].update(native_input_binding={})):
            self.record = copy.deepcopy(baseline)
            mutate(self.record)
            with self.assertRaises(ValueError): self.verify()

    def test_foreign_engine_version_console_role_or_rapier_receipts_refuse(self):
        original = copy.deepcopy(self.record['runtime'])
        substitutions = [('godot_version', 'foreign version'), ('godot_sha256', 'f' * 64),
                         ('godot_sha256', package.base.GODOT_EXECUTABLE_SHA256[package.base.GUI]),
                         ('rapier_sha256', 'f' * 64), ('godot_version', None), ('godot_sha256', None),
                         ('rapier_sha256', None)]
        for key, value in substitutions:
            self.record['runtime'] = copy.deepcopy(original)
            if value is None: self.record['runtime'].pop(key)
            else: self.record['runtime'][key] = value
            with self.subTest(field=key, value=value), self.assertRaisesRegex(ValueError, 'shipped pins'):
                self.verify()
        self.record['runtime'] = original
        with patch.object(common, 'git', return_value=b'foreign non-pointer bytes'):
            with self.assertRaisesRegex(ValueError, 'canonical source-pinned Rapier'): self.verify()

    def test_process_failures_and_censored_completion_refuse(self):
        original = copy.deepcopy(self.case())
        for key, value in (('returncode', 1), ('status', 'skipped'), ('natural_completion', False),
                           ('skip_messages', ['SKIP native unavailable']), ('diagnostic_error', True),
                           ('capture_error', 'truncated output'), ('timeout_diagnostic_error', 'missing observer')):
            case = self.case()
            case.clear(); case.update(copy.deepcopy(original)); case[key] = value
            with self.subTest(field=key), self.assertRaises(ValueError): self.verify()

    def test_missing_or_rewritten_semantic_witness_refuses(self):
        case = self.case()
        raw = (self.folder / case['log']).read_text()
        del case['receipt']
        with self.assertRaisesRegex(ValueError, 'semantic'): self.verify()
        case['receipt'] = {'schema': 'objectshard-mainline-actor-publication-v1', 'checks': 9000, 'failures': []}
        with self.assertRaisesRegex(ValueError, 'completion differs'): self.verify()
        self.rewrite_log(case, raw + raw)
        with self.assertRaises(ValueError): self.verify()

    def test_error_or_skip_cannot_hide_behind_rehashed_success(self):
        case = self.case()
        raw = (self.folder / case['log']).read_text()
        for suffix in ('SCRIPT ERROR: native refused\n', 'SKIP missing renderer\n', 'Case was skipped\n'):
            self.rewrite_log(case, raw + suffix)
            with self.subTest(suffix=suffix), self.assertRaisesRegex(ValueError, 'failure or skip'):
                self.verify()

    def test_changed_log_and_path_escape_refuse(self):
        case = self.case()
        (self.folder / case['log']).write_text('changed bytes\n')
        with self.assertRaises(ValueError): self.verify()
        case['log'] = '../foreign.log'
        with self.assertRaises(ValueError): self.verify()

    def test_changed_or_omitted_executed_fixture_refuses(self):
        name = 'godot/tests/test_object_shard_mainline_actor_publication.gd'
        expected = self.record['executed_script_inputs'].pop(name)
        with self.assertRaisesRegex(ValueError, 'script custody'): self.verify()
        self.record['executed_script_inputs'][name] = expected
        (self.root / name).write_text('changed after execution')
        with self.assertRaisesRegex(ValueError, 'executed source'): self.verify()


class ExtractedRouteTests(unittest.TestCase):
    def setUp(self):
        # Reader-only custody fixtures; no Godot or graphical execution claim.
        self.record = {'render_requested': True, 'cases': []}
        for display, registered in ((True, run_m4.COMPOUND), (False, run_m4.CONTROLLED)):
            for name, _ in registered:
                self.record['cases'].append({'name': name, 'requires_display': display,
                    'command': ['unit-engine', *([] if display else ['--headless']),
                                '--script', 'res://tests/' + name + '.gd']})

    def test_three_graphical_compounds_and_separate_headless_controls_are_required(self):
        routes = extracted.verify_compound_routes(self.record)
        self.assertEqual(routes['compound_cases'], [name for name, _ in run_m4.COMPOUND])
        self.assertEqual(routes['controlled_cases'], [name for name, _ in run_m4.CONTROLLED])

    def test_missing_duplicate_foreign_or_unrendered_routes_refuse(self):
        original = copy.deepcopy(self.record)
        variants = [dict(original, cases=original['cases'][:index] + original['cases'][index + 1:])
                    for index in range(len(original['cases']))]
        variants += [dict(original, cases=original['cases'] + [case]) for case in original['cases']]
        variants += [dict(original, cases=original['cases'] + [{'name': 'test_object_shard_mainline_foreign'}]),
                     dict(original, render_requested=False)]
        for record in variants:
            with self.subTest(record=record), self.assertRaisesRegex(ValueError, 'inventory'):
                extracted.verify_compound_routes(record)

    def test_mislabeled_or_changed_actual_execution_routes_refuse(self):
        for index, original in enumerate(self.record['cases']):
            variants = [dict(original, requires_display=not original['requires_display']),
                        dict(original, command=['unit-engine', '--script', 'res://tests/foreign.gd'])]
            command = list(original['command'])
            if '--headless' in command: command.remove('--headless')
            else: command.append('--headless')
            variants.append(dict(original, command=command))
            for changed in variants:
                record = copy.deepcopy(self.record)
                record['cases'][index] = changed
                with self.subTest(case=original['name'], changed=changed), self.assertRaisesRegex(ValueError, 'display route'):
                    extracted.verify_compound_routes(record)


class AdapterIsolationTests(unittest.TestCase):
    def test_actual_child_inherits_explicit_selected_controls_and_scope_restores(self):
        with patch.dict(os.environ, {'CYBERSAND_DIAG_PHYSICS_PUBLICATION': 'foreign',
                                    'CYBERSAND_DIAG_UNKNOWN_TEST_SELECTOR': 'must disappear',
                                    'CYBERSAND_TEST_SENTINEL': 'preserved'}):
            previous = dict(os.environ)
            with run_m4.selected_execution_environment():
                command = [sys.executable, '-c',
                           'import json,os,sys;print(json.dumps({k:os.environ.get(k) for k in sys.argv[1:]}))',
                           *common.SELECTORS, 'CYBERSAND_DIAG_UNKNOWN_TEST_SELECTOR', 'CYBERSAND_TEST_SENTINEL']
                child = json.loads(subprocess.check_output(command, text=True, timeout=10))
                self.assertEqual({key: child[key] for key in common.SELECTORS}, common.SELECTORS)
                self.assertIsNone(child['CYBERSAND_DIAG_UNKNOWN_TEST_SELECTOR'])
                self.assertEqual(child['CYBERSAND_TEST_SENTINEL'], 'preserved')
            self.assertEqual(dict(os.environ), previous)

    def test_failed_child_scope_still_restores_original_environment(self):
        previous = dict(os.environ)
        with self.assertRaisesRegex(RuntimeError, 'intentional child refusal'):
            with run_m4.selected_execution_environment():
                raise RuntimeError('intentional child refusal')
        self.assertEqual(dict(os.environ), previous)

    def test_structural_observer_preserves_historical_command(self):
        original = extracted.cold.command_line(r'C:\Windows\System32\cmd.exe', r'C:\Owner (check) Ω')
        observer = extracted.structural_observer()
        structural = observer.command_line(r'C:\Windows\System32\cmd.exe', r'C:\Owner (check) Ω')
        self.assertIn('Open Structural Tower.cmd', structural)
        self.assertIn('--hosted-smoke --recording on', structural)
        self.assertIn('opengl3_angle', structural)
        self.assertEqual(original, extracted.cold.command_line(r'C:\Windows\System32\cmd.exe', r'C:\Owner (check) Ω'))
        self.assertIn('Open Workbench.cmd', original)

    def test_linker_adapter_does_not_change_historical_admission(self):
        spec = importlib.util.spec_from_file_location('_historical_linker_for_test',
            HERE.parent / 'pubpres_mainline/extracted_linker_audit.py')
        original = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(original)
        self.assertEqual(original.MANIFEST, 'PUBPRES-MAINLINE-EVALUATOR.json')
        self.assertEqual(original.QUALIFICATION_SCHEMA, 'pubpres-mainline-cross-feature-v1')
        self.assertEqual(extracted_linker_audit._reader.QUALIFICATION_SCHEMA, 'objectshard-mainline-cross-feature-v1')
        self.assertNotEqual(original.audit.__globals__, extracted_linker_audit.audit.__globals__)

    def test_source_gate_preserves_structural_opt_in(self):
        ordinary = package.command('ordinary').decode('ascii')
        structural = package.command('m4-tower').decode('ascii')
        self.assertIn('--scene ordinary', ordinary)
        self.assertNotIn('--objectshard-m4-workbench', ordinary)
        self.assertIn('--scene m4-tower', structural)
        self.assertIn('DisableDelayedExpansion', structural)
        self.assertIn('"%~dp0."', structural)


if __name__ == '__main__':
    unittest.main()
