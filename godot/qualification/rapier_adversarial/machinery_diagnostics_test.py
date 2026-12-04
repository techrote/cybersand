#!/usr/bin/env python3
"""Regression tests for diagnostic evidence rejection and strict fault controls.

Analytic test records exercise the reader, not the physical engine. Optional
--campaign paths re-read preserved real-engine receipts without rewriting them.
"""
from __future__ import annotations

import argparse
from copy import deepcopy
import json
import math
from pathlib import Path
import tempfile
import unittest

import machinery_diagnostics as diagnostic

CAMPAIGNS = []
PROCESS = {'returncode': 0, 'timed_out': False, 'runtime_errors': False}


def request(name='impact_x64'):
    return deepcopy(next(row for row in diagnostic.catalog() if row['id'] == 'machinery_diagnostics_' + name))


def state(x, velocity, mass, other=None, impulse=0.0, report_limit=64):
    contacts = [] if other is None else [{'other': other, 'local_position': [x, 50.0],
                                        'collider_position': [x, 50.0], 'normal': [1.0, 0.0],
                                        'impulse': [impulse, 0.0]}]
    return {'position': [x, 50.0], 'velocity': [velocity, 0.0], 'angle': 0.0,
            'angular_velocity': 0.0, 'mass': mass, 'mode': 2, 'sleeping': False,
            'finite': True, 'direct_state_present': True, 'contacts': contacts,
            'report_limit': report_limit, 'force_threshold': 0.0, 'depth_threshold': None}


def analytic_record(cfg, visible=False):
    """One head-on inelastic pair, with no external force or energy source."""
    if cfg['scenario'] != 'impact' or cfg['pairs'] != 1:
        raise ValueError('The analytic reader fixture is exactly one impact pair')
    x, v, target_mass, projectile_mass = cfg['origin_x'], cfg['velocity'], cfg['target_mass'], cfg['projectile_mass']
    common = projectile_mass * v / (target_mass + projectile_mass)
    limit = cfg['report_limit']
    initial = {'target_00': state(x, 0.0, target_mass, report_limit=limit),
               'projectile_00': state(x - 45.0, v, projectile_mass, report_limit=limit)}
    samples = []
    for step in range(1, cfg['steps'] + 1):
        colliding = step >= 13 and cfg['fault'] not in ('disable_collision', 'skip_step')
        skipped = cfg['fault'] == 'skip_step'
        target_x = x + max(0, step - 12) * common / 60 if colliding else x
        projectile_x = target_x - 7.0 if colliding else x - 45.0 + (0 if skipped else step * v / 60)
        impulse = target_mass * common if colliding and step == 13 else 0.0
        contact = visible and colliding and limit > 0
        states = {'target_00': state(target_x, common if colliding else 0.0, target_mass,
                                    'projectile_00' if contact else None, impulse, limit),
                  'projectile_00': state(projectile_x, common if colliding else v, projectile_mass,
                                        'target_00' if contact else None, -impulse, limit)}
        counts = {key: len(value['contacts']) for key, value in states.items()}
        samples.append({'step': step, 'engine_physics_frame': 1, 'states': states,
                        'phase_contact_counts': {'before': counts.copy(), 'after_step': counts.copy(), 'after_flush': counts.copy()},
                        'pair_impulses': [{'pair': 0, 'target': [impulse, 0.0], 'projectile': [-impulse, 0.0]}]})
    return {'schema': 'cybersand.rapier-adversarial.machinery-diagnostics.v1',
            'configuration': deepcopy(cfg), 'completed': True, 'initial': initial,
            'samples': samples, 'impulses': [], 'steps_requested': cfg['steps'],
            'manual_steps_executed': 0 if cfg['fault'] == 'skip_step' else cfg['steps'],
            'automatic': False, 'engine_physics_frames_elapsed': 0,
            'bodies_created': 2, 'bodies_removed': 2, 'live_bodies': 0,
            'callback_observations': {key: {'calls': 0, 'contact_sum': 0, 'max_contacts': 0, 'first_contact': {}} for key in initial},
            'depth_threshold_api_supported': False,
            'project_settings': {'predictive_allowance': 0.02, 'length_unit': 100.0}}


class MachineryDiagnosticReaderTests(unittest.TestCase):
    def evaluate(self, cfg=None, receipt=None, process=None):
        cfg = request() if cfg is None else cfg
        receipt = analytic_record(cfg) if receipt is None else receipt
        return diagnostic.evaluate(receipt, cfg, PROCESS if process is None else process)

    def test_analytic_transfer_without_contact_visibility_passes_physical_scope(self):
        result = self.evaluate()
        self.assertEqual('PASS', result['disposition'])
        self.assertEqual(0, result['pairs'][0]['target_contacts'])
        self.assertTrue(result['pairs'][0]['physical_transfer'])
        self.assertLess(result['pairs'][0]['momentum_max_error'], 0.01)

    def test_contact_requirement_remains_an_independent_failure(self):
        cfg = request('contact_x224')
        result = self.evaluate(cfg)
        self.assertEqual(['MD_CONTACT_NOT_VISIBLE'], result['failed_check_codes'])
        self.assertEqual('FAIL', result['disposition'])
        self.assertTrue(result['pairs'][0]['physical_transfer'])

    def test_visible_contact_has_a_distinct_positive(self):
        cfg = request('contact_x64')
        self.assertEqual('PASS', self.evaluate(cfg, analytic_record(cfg, visible=True))['disposition'])

    def test_reporting_disabled_control_detects_only_visibility_fault(self):
        cfg = request('contact_disabled_control')
        result = self.evaluate(cfg)
        self.assertEqual('CONTROL_DETECTED', result['disposition'])
        self.assertEqual(['MD_CONTACT_NOT_VISIBLE'], result['failed_check_codes'])
        self.assertEqual('FAIL', result['outcome'])

    def test_collision_disabled_control_requires_actual_transfer(self):
        cfg = request('collision_disabled_control')
        result = self.evaluate(cfg)
        self.assertEqual('CONTROL_DETECTED', result['disposition'])
        self.assertEqual(['MD_IMPACT_TRANSFER_MISSING'], result['failed_check_codes'])

    def test_skipped_integrations_cannot_be_counted_as_physics(self):
        cfg = request('no_step_control')
        result = self.evaluate(cfg)
        self.assertEqual('CONTROL_DETECTED', result['disposition'])
        self.assertEqual(['MD_FIRST_ADVANCE_MISSING', 'MD_IMPACT_TRANSFER_MISSING'], result['failed_check_codes'])
        self.assertEqual(0, result['manual_steps_executed'])

    def test_missed_control_is_not_a_success(self):
        cfg = request('contact_disabled_control')
        cfg['report_limit'] = 64
        result = self.evaluate(cfg, analytic_record(cfg, visible=True))
        self.assertEqual('CONTROL_MISSED', result['disposition'])
        self.assertFalse(result['expectation_met'])

    def test_required_fault_among_unrelated_failures_is_invalid(self):
        cfg = request('contact_disabled_control')
        record = analytic_record(cfg)
        record['samples'][-1]['states']['target_00']['velocity'][0] += 1000
        result = self.evaluate(cfg, record)
        self.assertIn('MD_CONTACT_NOT_VISIBLE', result['failed_check_codes'])
        self.assertIn('MD_MOMENTUM_NOT_CONSERVED', result['failed_check_codes'])
        self.assertIn('MD_ENERGY_INCREASE', result['failed_check_codes'])
        self.assertEqual('CONTROL_INVALID', result['disposition'])

    def test_a_subset_of_required_control_faults_is_invalid(self):
        cfg = request('no_step_control')
        record = analytic_record(cfg)
        record['samples'][0]['states']['projectile_00']['position'][0] += 3.0
        result = self.evaluate(cfg, record)
        self.assertEqual(['MD_IMPACT_TRANSFER_MISSING'], result['failed_check_codes'])
        self.assertEqual('CONTROL_INVALID', result['disposition'])

    def test_process_error_invalidates_an_otherwise_detected_control(self):
        cfg = request('contact_disabled_control')
        for changed in ({'returncode': 1}, {'timed_out': True}, {'runtime_errors': True}):
            with self.subTest(changed=changed):
                result = self.evaluate(cfg, process=dict(PROCESS, **changed))
                self.assertEqual('CONTROL_INVALID', result['disposition'])
                self.assertFalse(result['expectation_met'])

    def test_truncated_and_duplicate_observations_are_rejected(self):
        cfg = request()
        for mutation in ('truncate', 'duplicate'):
            record = analytic_record(cfg)
            if mutation == 'truncate':
                record['samples'].pop()
            else:
                record['samples'][5]['step'] = 5
            with self.subTest(mutation=mutation):
                result = self.evaluate(cfg, record)
                self.assertEqual('FAIL', result['disposition'])
                self.assertTrue(result['errors'])

    def test_initial_and_live_roster_corruption_fails_closed(self):
        cfg = request()
        for mutation in ('initial_none', 'initial_missing', 'sample_missing'):
            record = analytic_record(cfg)
            if mutation == 'initial_none':
                record['initial'] = None
            elif mutation == 'initial_missing':
                record['initial'].pop('target_00')
            else:
                record['samples'][4]['states'].pop('target_00')
            with self.subTest(mutation=mutation):
                result = self.evaluate(cfg, record)
                self.assertEqual('FAIL', result['disposition'])
                self.assertTrue(result['errors'])

    def test_nonfinite_or_malformed_state_is_rejected(self):
        cfg = request()
        for value in ([math.nan, 0], [math.inf, 0], ['fast', 0], None, [1]):
            record = analytic_record(cfg)
            record['samples'][2]['states']['projectile_00']['velocity'] = value
            with self.subTest(value=value):
                result = self.evaluate(cfg, record)
                self.assertEqual('FAIL', result['disposition'])
                self.assertIn('body_state_schema', result['errors'])

    def test_missing_or_malformed_pair_impulse_is_not_silently_zero(self):
        cfg = request()
        for value in (None, [], [{'pair': 0, 'target': [math.inf, 0], 'projectile': [0, 0]}]):
            record = analytic_record(cfg)
            record['samples'][2]['pair_impulses'] = value
            with self.subTest(value=value):
                result = self.evaluate(cfg, record)
                self.assertEqual('FAIL', result['disposition'])
                self.assertIn('pair_impulse_schema', result['errors'])

    def test_fabricated_semantic_count_and_lifetime_do_not_pass(self):
        cfg = request()
        for key, value, code in (('manual_steps_executed', 119, 'manual_step_count'),
                                 ('bodies_removed', 1, 'unbalanced_lifetime'),
                                 ('live_bodies', 1, 'unbalanced_lifetime'),
                                 ('steps_requested', 119, 'requested_step_count')):
            record = analytic_record(cfg)
            record[key] = value
            with self.subTest(key=key):
                result = self.evaluate(cfg, record)
                self.assertEqual('FAIL', result['disposition'])
                self.assertIn(code, result['errors'])

    def test_changed_configuration_is_not_accepted(self):
        cfg = request()
        record = analytic_record(cfg)
        record['configuration']['origin_x'] = 224
        self.assertIn('configuration_identity', self.evaluate(cfg, record)['errors'])

    def test_contact_caps_and_unknown_contact_owners_are_checked(self):
        cfg = request('contact_x64')
        for mutation in ('cap', 'owner', 'normal'):
            record = analytic_record(cfg, visible=True)
            state = record['samples'][12]['states']['target_00']
            if mutation == 'cap':
                state['report_limit'] = 0
            elif mutation == 'owner':
                state['contacts'][0]['other'] = 'retired_body'
            else:
                state['contacts'][0]['normal'] = [math.nan, 0]
            with self.subTest(mutation=mutation):
                self.assertTrue(self.evaluate(cfg, record)['errors'])

    def test_physical_digest_excludes_report_only_visibility(self):
        cfg = request()
        absent = self.evaluate(cfg, analytic_record(cfg))
        visible = self.evaluate(cfg, analytic_record(cfg, visible=True))
        self.assertEqual(absent['physical_trace_sha256'], visible['physical_trace_sha256'])
        self.assertNotEqual(absent['pairs'][0]['target_contacts'], visible['pairs'][0]['target_contacts'])

    def test_physical_digest_detects_a_pose_change(self):
        cfg = request()
        record = analytic_record(cfg)
        first = self.evaluate(cfg, record)
        record['samples'][-1]['states']['target_00']['position'][0] += 0.125
        changed = self.evaluate(cfg, record)
        self.assertNotEqual(first['physical_trace_sha256'], changed['physical_trace_sha256'])

    def test_unsupported_depth_treatment_is_explicit(self):
        cfg = request()
        cfg['depth_threshold'] = 1.0
        result = self.evaluate(cfg)
        self.assertEqual(['depth_threshold'], result['unsupported_treatments'])

    def test_callback_witness_requires_one_callback_per_actual_step(self):
        cfg = request('callback_step_witness')
        record = analytic_record(cfg)
        record['callbacks_before_teardown'] = {key: {'calls': cfg['steps']} for key in record['initial']}
        self.assertEqual('PASS', self.evaluate(cfg, record)['disposition'])
        record['callbacks_before_teardown']['target_00']['calls'] += 1
        result = self.evaluate(cfg, record)
        self.assertEqual(['MD_CALLBACK_MULTIPLICITY'], result['failed_check_codes'])
        self.assertEqual('FAIL', result['disposition'])

    def test_duplicate_flush_control_is_detected_without_counting_extra_steps(self):
        cfg = request('callback_duplicate_flush_control')
        record = analytic_record(cfg)
        record['callbacks_before_teardown'] = {key: {'calls': cfg['steps'] * 2} for key in record['initial']}
        result = self.evaluate(cfg, record)
        self.assertEqual('CONTROL_DETECTED', result['disposition'])
        self.assertEqual(['MD_CALLBACK_MULTIPLICITY'], result['failed_check_codes'])
        self.assertEqual(cfg['steps'], result['manual_steps_executed'])
        record.pop('callbacks_before_teardown')
        self.assertEqual('CONTROL_INVALID', self.evaluate(cfg, record)['disposition'])

    def test_missing_internal_exports_invalidate_the_capture_claim(self):
        cfg = request('state_export_x64')
        record = analytic_record(cfg)
        self.assertIn('state_export_obligation', self.evaluate(cfg, record)['errors'])
        record['state_exports'] = [{'step': step, 'name': f'state_{step:04d}.json', 'sha256': '0' * 64}
                                   for step in cfg['export_steps']]
        self.assertEqual('PASS', self.evaluate(cfg, record)['disposition'])
        for key, value in (('step', 12.0), ('name', '../state_0012.json'), ('sha256', 'z' * 64)):
            altered = deepcopy(record)
            altered['state_exports'][0][key] = value
            with self.subTest(key=key):
                self.assertIn('state_export_schema', self.evaluate(cfg, altered)['errors'])

    def test_export_metadata_cannot_substitute_for_retained_state_bytes(self):
        cfg = request('state_export_x64')
        record = analytic_record(cfg)
        record['state_exports'] = []
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            for step in cfg['export_steps']:
                name = f'state_{step:04d}.json'
                (directory / name).write_text('{}\n')
                record['state_exports'].append({'step': step, 'name': name, 'sha256': diagnostic.sha(directory / name)})
            self.assertEqual([], diagnostic.validate_export_artifacts(record, cfg, directory))
            (directory / 'state_0012.json').write_text('{"changed":true}\n')
            (directory / 'state_0013.json').unlink()
            errors = diagnostic.validate_export_artifacts(record, cfg, directory)
            self.assertEqual(['state_0012.json:hash_mismatch', 'state_0013.json:missing'], errors)
            result = self.evaluate(cfg, record, dict(PROCESS, artifact_errors=errors))
            self.assertIn('state_export_artifact', result['errors'])
            self.assertEqual('FAIL', result['disposition'])

    def test_runtime_admission_never_silently_changes_the_linux_pin(self):
        self.assertEqual(diagnostic.GODOT_SHA256, diagnostic.expected_engine_hash('Linux', None)[0])
        for system, supplied in (('Linux', '0' * 64), ('Windows', None), ('Windows', 'z' * 64), ('Darwin', '0' * 64)):
            with self.subTest(system=system, supplied=supplied), self.assertRaises(ValueError):
                diagnostic.expected_engine_hash(system, supplied)
        self.assertEqual('a' * 64, diagnostic.expected_engine_hash('Windows', 'A' * 64)[0])
        self.assertTrue(diagnostic.runtime_selection('Linux')[0].as_posix().endswith('.so'))
        self.assertTrue(diagnostic.runtime_selection('Windows')[0].as_posix().endswith('.dll'))
        with self.assertRaises(ValueError):
            diagnostic.runtime_selection('Darwin')

    def test_preserved_actual_receipts_retain_their_dispositions(self):
        if not CAMPAIGNS:
            self.skipTest('Supply --campaign to re-read preserved actual-engine evidence')
        for campaign_path in CAMPAIGNS:
            root = Path(campaign_path)
            campaign = json.loads((root / 'campaign.json').read_text())
            for original in campaign['results']:
                directory = root / original['label']
                with self.subTest(case=directory):
                    cfg = json.loads((directory / 'request.json').read_text())
                    receipt = json.loads((directory / 'receipt.json').read_text())
                    process = json.loads((directory / 'process.json').read_text())
                    self.assertEqual([], diagnostic.validate_export_artifacts(receipt, cfg, directory))
                    result = diagnostic.evaluate(receipt, cfg, process)
                    self.assertEqual(original['disposition'], result['disposition'])
                    self.assertEqual(original['failed_check_codes'], result.get('failed_check_codes', []))
                    self.assertEqual(original['errors'], result['errors'])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(add_help=False)
    parser.add_argument('--campaign', action='append', default=[])
    args, remaining = parser.parse_known_args()
    CAMPAIGNS[:] = args.campaign
    unittest.main(argv=[__file__] + remaining)
