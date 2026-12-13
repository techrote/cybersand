"""Evidence-reader and bounded child-process negative controls."""
import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest
import run_rapier_adversarial as lab
POLICY = json.loads(lab.POLICY.read_text())

def valid():
    q = {'id': 'freefall', 'case': 'freefall', 'warmup': 0, 'bodies': 1, 'seed': 42, 'steps': 3, 'adapter': 'direct', 'capacity': 16, 'expected': 'pass'}
    q['oracle_contract'] = json.loads(lab.ORACLES.read_text())['cases']['freefall']
    q['oracle_contract_sha256'] = lab.digest(lab.ORACLES)
    s = [{'step': n, 'finite': True, 'step_usec': 100} for n in (1, 2, 3)]
    r = {'schema': 'cybersand.rapier-adversarial.receipt.v1', 'case': 'freefall', 'configuration': q.copy(), 'completed': True, 'steps_completed': 3, 'semantic_steps': 3, 'checks': [{'code': code, 'passed': True} for code in ('witness', 'freefall_displacement', 'freefall_velocity')], 'failures': 0, 'resource_accounting': {'created': 1, 'removed': 1, 'live_bodies': 0, 'live_joints': 0, 'scope': 'fixture_registered_resources', 'excludes': ['adapter_internal_RIDs', 'backend_internal_resources']}, 'timing': {'loop_usec': 3000}, 'metrics': {}}
    chain = ''
    for row in s:
        row.update(generation=1, bodies=1, dynamic_bodies=1, static_bodies=0, shapes=1, joints=0, sleeping=0, reported_contact_points=0, contact_report_saturated_bodies=0, godot_static_memory_bytes=1000, max_speed=1.0, semantic_step_executed=True)
        for key in ('solver_usec', 'flush_usec', 'publication_usec', 'observer_usec', 'fixture_usec', 'turn_before_observer_usec'):
            row[key] = 10
        row['turn_before_observer_usec'] = 110
        row['state_digest'] = hashlib.sha256(str(row['step']).encode()).hexdigest()
        chain = hashlib.sha256((chain + row['state_digest']).encode()).hexdigest()
        row['trace_digest'] = chain
    r['trace_digest'] = chain
    r['physics_outcome'] = 'PASS'
    r['final_state'] = [['body', 'dynamic', 0, 0, 0, 1, 0, 0, False, 1]]
    bind_final(r, s)
    r['cost_usec'] = dict.fromkeys(('create', 'destroy', 'teardown', 'reconstruction', 'create_max', 'destroy_max', 'teardown_max', 'reconstruction_max'), 100)
    return r, s, {'timed_out': False, 'returncode': 0}, q

def bind_final(receipt, samples):
    serialized = json.dumps(receipt['final_state'], separators=(',', ':'))
    receipt['final_state_serialized'] = serialized
    receipt['final_state_digest'] = hashlib.sha256(serialized.encode()).hexdigest()
    samples[-1]['state_digest'] = receipt['final_state_digest']
    chain = ''
    for row in samples:
        chain = hashlib.sha256((chain + row['state_digest']).encode()).hexdigest()
        row['trace_digest'] = chain
    receipt['trace_digest'] = chain


class EvidenceTests(unittest.TestCase):
    def evaluate(self, values, **kwargs):
        return lab.evaluate(*values, POLICY, **kwargs)

    def test_positive(self):
        self.assertEqual(self.evaluate(valid())['outcome'], 'PASS')

    def test_real_case_id_swap_is_not_freefall_evidence(self):
        # Exact shape of the retained real-engine counterexample: receipt.case
        # says freefall, cfg.id selects a static shape_population fixture path.
        v = valid(); v[0]['configuration']['id'] = 'shape_population'
        v[0]['checks'] = [{'code': 'matrix_body_created', 'passed': True}]
        result = self.evaluate(v)
        self.assertIn('configuration_identity:id', result['errors'])
        self.assertIn('missing_required_oracle:freefall_displacement', result['errors'])
        self.assertFalse(result['expectation_met'])

    def test_complete_configuration_identity(self):
        for key, original, changed in [('bodies', 1, True), ('warmup', 0, 999),
                                       ('module', 'registered.gd', 'other.gd'),
                                       ('load_geometry', 'compound', 'single')]:
            with self.subTest(key=key):
                v = valid(); v[3][key] = original; v[0]['configuration'][key] = changed
                self.assertIn('configuration_identity:' + key, self.evaluate(v)['errors'])

    def test_shape_matrix_requires_delivered_population(self):
        for key, observed in [('shapes', 1), ('bodies', 2), ('static_bodies', 1), ('dynamic_bodies', 0)]:
            with self.subTest(key=key):
                v = valid(); q = v[3]
                q.update(id='shape_population', case='shape_population', colliders=4, static_ratio=0.0)
                q['oracle_contract'] = json.loads(lab.ORACLES.read_text())['cases']['shape_population']
                v[0].update(case=q['id'], configuration=q.copy(), checks=[{'code': 'matrix_body_created', 'passed': True}])
                for row in v[1]: row['shapes'] = 4
                self.assertTrue(self.evaluate(v)['expectation_met'])
                v[1][0][key] = observed
                self.assertIn('matrix_population_mismatch:' + key, self.evaluate(v)['errors'])

    def test_shape_matrix_noninteger_static_fraction_rounds_like_fixture(self):
        v = valid(); q = v[3]
        q.update(id='shape_population', case='shape_population', colliders=4, static_ratio=0.01)
        q['oracle_contract'] = json.loads(lab.ORACLES.read_text())['cases']['shape_population']
        v[0].update(case=q['id'], configuration=q.copy(), checks=[{'code': 'matrix_body_created', 'passed': True}])
        for row in v[1]: row.update(shapes=4, static_bodies=1, dynamic_bodies=0)
        v[0]['final_state'][0][1] = 'static'; bind_final(v[0], v[1])
        self.assertTrue(self.evaluate(v)['expectation_met'])

    def test_every_lifecycle_maximum_is_bounded_by_its_total(self):
        for name in ('create', 'destroy', 'teardown', 'reconstruction'):
            with self.subTest(name=name):
                v = valid(); v[0]['cost_usec'][name + '_max'] = 60000000
                self.assertIn('lifecycle_cost_max_exceeds_total:' + name, self.evaluate(v)['errors'])

    def test_finite_final_state_must_match_sample_digest(self):
        v = valid(); v[0]['final_state'][0][2] = 12345
        self.assertIn('final_state_projection_mismatch', self.evaluate(v)['errors'])
        v[0]['final_state_serialized'] = json.dumps(v[0]['final_state'])
        v[0]['final_state_digest'] = hashlib.sha256(v[0]['final_state_serialized'].encode()).hexdigest()
        self.assertIn('final_state_digest_mismatch', self.evaluate(v)['errors'])

    def test_final_modes_must_match_measured_population(self):
        v = valid(); v[0]['final_state'][0][1] = 'static'; bind_final(v[0], v[1])
        self.assertIn('final_state_count_contradiction', self.evaluate(v)['errors'])

    def test_nonfinite_unknown_sample_field_is_rejected(self):
        v = valid(); v[1][0]['unrecognized_field'] = float('nan')
        self.assertIn('non_json_sample_value', self.evaluate(v)['errors'])

    def test_unrelated_success_cannot_replace_physical_oracles(self):
        v = valid(); v[0]['checks'] = [{'code': 'unrelated', 'passed': True}]
        self.assertIn('missing_required_oracle:freefall_velocity', self.evaluate(v)['errors'])

    def test_contract_cannot_be_redefined_by_receipt_or_request(self):
        v = valid(); v[3]['oracle_contract'] = {'required_checks': []}
        v[0]['configuration'] = v[3].copy()
        self.assertIn('oracle_contract_identity', self.evaluate(v)['errors'])

    def test_missing_negative_receipt_is_control_invalid(self):
        v = list(valid()); v[3]['expected'] = 'fail'; v[0] = None
        self.assertEqual(self.evaluate(v)['disposition'], 'CONTROL_INVALID')

    def test_complete_prefix_with_malformed_tail_is_invalid(self):
        for tail in ('{broken', '{"x":NaN}', '{"x":1e999}', '{"x":1,"x":2}', '\ufffd'):
            with self.subTest(tail=tail), tempfile.TemporaryDirectory() as directory:
                v = valid(); path = Path(directory) / 'samples.jsonl'
                path.write_text(''.join(json.dumps(row) + '\n' for row in v[1]) + tail, encoding='utf-8')
                rows = lab.load_jsonl(path)
                self.assertEqual(len(rows), 3)
                self.assertIn('malformed_jsonl_line:4', rows.errors)
                self.assertFalse(lab.evaluate(v[0], rows, v[2], v[3], POLICY)['expectation_met'])

    def test_invalid_utf8_tail_preserves_parsed_prefix(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'samples.jsonl'
            path.write_bytes(b'{"step":1}\n\xff')
            rows = lab.load_jsonl(path)
            self.assertEqual(rows, [{'step': 1}])
            self.assertEqual(rows.errors, ['malformed_jsonl_line:2'])

    def test_missing_receipt(self):
        v = list(valid()); v[0] = None
        self.assertIn('missing_receipt', self.evaluate(v)['errors'])

    def test_incomplete_steps(self):
        v = valid(); v[0]['completed'] = False
        self.assertIn('incomplete_steps', self.evaluate(v)['errors'])

    def test_missing_samples(self):
        v = valid(); v[1].pop()
        self.assertIn('missing_or_nonconsecutive_samples', self.evaluate(v)['errors'])

    def test_duplicate_steps(self):
        v = valid(); v[1][1]['step'] = 1
        self.assertFalse(self.evaluate(v)['expectation_met'])

    def test_noop_counter(self):
        v = valid(); v[0]['semantic_steps'] = 0
        self.assertIn('semantic_step_count', self.evaluate(v)['errors'])

    def test_case_swap(self):
        v = valid(); v[0]['case'] = 'other'
        self.assertIn('case_identity', self.evaluate(v)['errors'])

    def test_seed_swap(self):
        v = valid(); v[0]['configuration']['seed'] = 999
        self.assertIn('configuration_identity:seed', self.evaluate(v)['errors'])

    def test_failure_not_hidden_by_latency(self):
        v = valid(); v[0]['checks'][0]['passed'] = False
        v[0]['physics_outcome'] = 'FAIL'
        v[0]['failures'] = 1; v[2]['returncode'] = 1
        self.assertEqual(self.evaluate(v)['outcome'], 'FAIL')

    def test_failure_count(self):
        v = valid(); v[0]['failures'] = 1
        self.assertIn('check_accounting', self.evaluate(v)['errors'])

    def test_empty_checks(self):
        v = valid(); v[0]['checks'] = []
        self.assertFalse(self.evaluate(v)['expectation_met'])

    def test_resource_leak(self):
        v = valid(); v[0]['resource_accounting']['live_joints'] = 1
        self.assertIn('unbalanced_lifetime', self.evaluate(v)['errors'])

    def test_runtime_error_after_receipt(self):
        self.assertFalse(self.evaluate(valid(), runtime_errors=True)['expectation_met'])

    def test_timeout_with_receipt(self):
        v = valid(); v[2]['timed_out'] = True
        self.assertFalse(self.evaluate(v)['expectation_met'])

    def test_negative_control_named_failure(self):
        v = valid(); v[3].update(expected='fail', expected_failure_codes=['no_motion']); v[0]['configuration'] = v[3].copy()
        self.assertEqual(self.evaluate(v)['disposition'], 'CONTROL_MISSED')
        v[0]['checks'][0] = {'code': 'wrong_failure', 'passed': False}
        v[0]['physics_outcome'] = 'FAIL'
        v[0]['failures'] = 1; v[2]['returncode'] = 1
        self.assertEqual(self.evaluate(v)['disposition'], 'CONTROL_INVALID')
        v[0]['checks'][0]['code'] = 'no_motion'
        self.assertEqual(self.evaluate(v)['disposition'], 'CONTROL_DETECTED')
        self.assertEqual(self.evaluate(v)['outcome'], 'FAIL')

    def test_control_cannot_hide_other_failure(self):
        v = valid(); v[3].update(expected='fail', expected_failure_codes=['no_motion']); v[0]['configuration'] = v[3].copy()
        v[0]['checks'] = [{'code': 'no_motion', 'passed': False}, {'code': 'unrelated', 'passed': False}]
        v[0]['failures'] = 2; v[2]['returncode'] = 1
        self.assertEqual(self.evaluate(v)['disposition'], 'CONTROL_INVALID')

    def test_control_requires_oracle(self):
        v = valid(); v[3]['expected'] = 'fail'
        v[0]['checks'][0]['passed'] = False; v[0]['failures'] = 1; v[2]['returncode'] = 1
        self.assertFalse(self.evaluate(v)['expectation_met'])

    def test_fixed_latency_envelopes(self):
        v = valid()
        for row in v[1]: row.update(step_usec=20000, turn_before_observer_usec=20010)
        v[0]['timing']['loop_usec'] = 65000
        self.assertEqual(self.evaluate(v)['outcome'], 'DEGRADED')
        for row in v[1]: row.update(step_usec=40000, turn_before_observer_usec=40010)
        v[0]['timing']['loop_usec'] = 125000
        self.assertEqual(self.evaluate(v)['outcome'], 'FAIL')

    def test_observer_in_rate(self):
        v = valid(); v[0]['timing']['loop_usec'] = 1000000
        r = self.evaluate(v)
        self.assertEqual(r['throughput']['instrumented_semantic_hz'], 3)
        self.assertEqual(r['outcome'], 'FAIL')

    def test_warmup_cannot_consume_all_samples(self):
        v = valid(); v[3]['warmup'] = 3; v[0]['configuration']['warmup'] = 3
        self.assertIn('no_measured_steps', self.evaluate(v)['errors'])

    def test_nonfinite(self):
        v = valid(); v[1][0]['finite'] = False
        self.assertIn('nonfinite_state', self.evaluate(v)['errors'])

    def test_quantiles(self):
        r = lab.quantiles(list(range(1, 101)))
        self.assertEqual((r['p50'], r['p95'], r['p99'], r['max']), (50, 95, 99, 100))

    def test_missing_timing_columns(self):
        v = valid(); del v[1][0]['step_usec']
        self.assertIn('sample_timing_schema', self.evaluate(v)['errors'])

    def test_negative_timing(self):
        v = valid()
        for row in v[1]: row['step_usec'] = -100000
        self.assertFalse(self.evaluate(v)['expectation_met'])

    def test_false_semantic_stream(self):
        v = valid()
        for row in v[1]: row['semantic_step_executed'] = False
        self.assertIn('semantic_stream_mismatch', self.evaluate(v)['errors'])

    def test_bad_digest(self):
        v = valid(); v[1][0]['state_digest'] = 'not-a-digest'
        self.assertIn('state_digest_schema', self.evaluate(v)['errors'])

    def test_broken_chain(self):
        v = valid(); v[1][0]['trace_digest'] = '0' * 64
        self.assertIn('trace_chain_mismatch', self.evaluate(v)['errors'])

    def test_empty_population(self):
        v = valid()
        for row in v[1]: row.update(bodies=0, dynamic_bodies=0)
        self.assertIn('empty_population_witness', self.evaluate(v)['errors'])

    def test_slow_teardown(self):
        v = valid(); v[0]['cost_usec']['teardown_max'] = 60000000
        self.assertEqual(self.evaluate(v)['outcome'], 'FAIL')

    def test_null_containers_fail_closed(self):
        for key in ('configuration', 'resource_accounting', 'cost_usec', 'timing', 'metrics', 'checks', 'final_state'):
            with self.subTest(key=key):
                v = valid(); v[0][key] = None
                self.assertFalse(self.evaluate(v)['expectation_met'])

    def test_malformed_numeric_evidence_fails_closed(self):
        for value in (None, '0', True, float('inf'), float('nan')):
            for target, key in (('sample', 'step_usec'), ('sample', 'bodies'), ('cost_usec', 'teardown_max'), ('timing', 'loop_usec')):
                with self.subTest(target=target, key=key, value=value):
                    v = valid()
                    (v[1][0] if target == 'sample' else v[0][target])[key] = value
                    self.assertFalse(self.evaluate(v)['expectation_met'])

    def test_non_object_rows_fail_closed(self):
        for key in ('samples', 'checks'):
            with self.subTest(key=key):
                v = valid()
                (v[1] if key == 'samples' else v[0]['checks'])[0] = None
                self.assertFalse(self.evaluate(v)['expectation_met'])

    def test_truthy_strings_are_not_verdicts(self):
        v = valid(); v[0]['completed'] = 'false'
        self.assertFalse(self.evaluate(v)['expectation_met'])
        v = valid(); v[0]['checks'][0]['passed'] = 'false'
        self.assertFalse(self.evaluate(v)['expectation_met'])

    def test_missing_lifetime_counts(self):
        v = valid(); del v[0]['resource_accounting']['created']; del v[0]['resource_accounting']['removed']
        self.assertIn('unbalanced_lifetime', self.evaluate(v)['errors'])

    def test_static_demotion_is_valid(self):
        v = valid()
        for row in v[1]: row.update(dynamic_bodies=0, static_bodies=1, sleeping=0)
        v[0]['final_state'][0][1] = 'static'
        bind_final(v[0], v[1])
        self.assertTrue(self.evaluate(v)['expectation_met'])

    def test_boolean_counts_fail_closed(self):
        for key in ('failures', 'semantic_steps', 'steps_completed'):
            with self.subTest(key=key):
                v = valid(); v[0][key] = False
                self.assertFalse(self.evaluate(v)['expectation_met'])

    def test_impossible_component_timer(self):
        v = valid(); v[1][0]['solver_usec'] = 100000000
        self.assertIn('sample_timing_contradiction', self.evaluate(v)['errors'])

    def test_impossible_loop_timer(self):
        v = valid(); v[0]['timing']['loop_usec'] = 100
        self.assertIn('loop_timing_contradiction', self.evaluate(v)['errors'])

    def test_invalid_receipt_still_serializes_as_failure(self):
        v = valid(); v[0]['trace_digest'] = float('nan')
        result = self.evaluate(v)
        self.assertFalse(result['expectation_met'])
        json.dumps(result, allow_nan=False)

    def test_malformed_final_projection(self):
        for row in (None, ['body'], ['body', 'dynamic', 0, 0, 0, 0, 0, 0, False, -1]):
            with self.subTest(row=row):
                v = valid(); v[0]['final_state'] = [row]
                self.assertIn('final_state_schema', self.evaluate(v)['errors'])

    def test_contradictory_physics_verdict(self):
        v = valid(); v[0]['physics_outcome'] = 'FAIL'
        self.assertIn('physics_verdict_contradiction', self.evaluate(v)['errors'])

    def test_negative_warmup(self):
        v = valid(); v[3]['warmup'] = -1
        self.assertIn('warmup_schema', self.evaluate(v)['errors'])

    def test_null_samples(self):
        v = list(valid()); v[1] = None
        self.assertFalse(self.evaluate(v)['expectation_met'])

class BoundedObserverTests(unittest.TestCase):
    def valid_bounded(self):
        r, s, p, q = valid()
        q.update(streaming_observer=True, sample_retention_limit=0, success_check_retention_limit=1)
        r['configuration'] = q.copy()
        r['sample_accounting'] = {'total': 3, 'retained': 0, 'dropped': 3}
        r['check_accounting'] = {'total': 5, 'retained': 1, 'successes_dropped': 4, 'failures_retained': 0}
        r['checks'] = [r['checks'][0]]
        r['check_counts'] = {'witness': {'passed': 3, 'failed': 0}, 'freefall_displacement': {'passed': 1, 'failed': 0}, 'freefall_velocity': {'passed': 1, 'failed': 0}}
        return r, s, p, q

    def evaluate(self, v):
        return lab.evaluate(*v, POLICY)

    def test_bounded_memory_keeps_complete_stream(self):
        self.assertEqual(self.evaluate(self.valid_bounded())['outcome'], 'PASS')

    def test_zero_total_checks_cannot_pass_bounded_observer(self):
        v = self.valid_bounded(); v[3]['success_check_retention_limit'] = 0
        v[0]['configuration'] = v[3].copy(); v[0]['checks'] = []
        v[0]['check_accounting'].update(total=0, retained=0, successes_dropped=0)
        v[0]['check_counts'] = {'witness': {'passed': 0, 'failed': 0}}
        result = self.evaluate(v)
        self.assertIn('no_oracle_invocations', result['errors'])
        self.assertFalse(result['expectation_met'])

    def test_bounded_memory_does_not_excuse_missing_stream(self):
        v = self.valid_bounded(); v[1].pop()
        self.assertFalse(self.evaluate(v)['expectation_met'])

    def test_missing_accounting_is_not_bounded_evidence(self):
        v = self.valid_bounded(); del v[0]['sample_accounting']
        self.assertIn('retention_accounting_schema', self.evaluate(v)['errors'])

    def test_retained_memory_over_budget_fails(self):
        v = self.valid_bounded(); v[0]['sample_accounting'].update(retained=3, dropped=0)
        self.assertIn('sample_retention_accounting', self.evaluate(v)['errors'])

    def test_omitted_failed_check_cannot_hide_in_aggregate(self):
        v = self.valid_bounded(); v[0]['check_counts']['witness']['failed'] = 1
        self.assertFalse(self.evaluate(v)['expectation_met'])

    def test_invented_success_counts_fail(self):
        v = self.valid_bounded(); v[0]['check_counts']['witness']['passed'] = 1000
        self.assertIn('check_retention_accounting', self.evaluate(v)['errors'])

    def test_zero_retained_successes_requires_complete_aggregate(self):
        v = self.valid_bounded(); v[3]['success_check_retention_limit'] = 0
        v[0]['configuration']['success_check_retention_limit'] = 0
        v[0]['checks'] = []
        v[0]['check_accounting'].update(retained=0, successes_dropped=5)
        self.assertTrue(self.evaluate(v)['expectation_met'])
        v[0]['check_counts'] = {}
        self.assertFalse(self.evaluate(v)['expectation_met'])

class ProcessTests(unittest.TestCase):
    def test_delayed_skip_requires_exact_semantic_sequence(self):
        v = valid()
        v[3].update(fault='skip_step_after_warmup', fault_after_step=1, expected='fail', expected_failure_codes=['witness'])
        v[0]['configuration'] = v[3].copy()
        v[0].update(semantic_steps=1, failures=1, physics_outcome='FAIL')
        v[0]['checks'][0]['passed'] = False
        v[2]['returncode'] = 1
        for row in v[1][1:]:
            row.update(semantic_step_executed=False, solver_usec=0, flush_usec=0, publication_usec=0)
        self.assertEqual(lab.evaluate(*v, POLICY)['disposition'], 'CONTROL_DETECTED')
        v[1][0]['semantic_step_executed'], v[1][1]['semantic_step_executed'] = False, True
        self.assertIn('fault_semantic_sequence', lab.evaluate(*v, POLICY)['errors'])
        v[3]['fault_after_step'] = 0
        v[0]['configuration']['fault_after_step'] = 0
        self.assertIn('fault_cutoff_schema', lab.evaluate(*v, POLICY)['errors'])

    def test_staging_isolates_mutable_sources(self):
        from unittest.mock import patch
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary); target = root / 'target'; source = root / 'lab'; output = root / 'output'
            (target / 'godot').mkdir(parents=True); (source / lab.LAB).mkdir(parents=True)
            (target / 'godot/project.godot').write_text('config_version=5\n')
            (target / 'godot/mutable.gd').write_text('original script')
            (source / lab.LAB / 'fixture.gd').write_text('fixture snapshot')
            for name in lab.runtime_paths():
                path = target / 'godot' / name; path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(b'immutable runtime bytes')
            with patch.object(lab, 'ROOT', source):
                staged = lab.stage(target, output)
            (staged / 'mutable.gd').write_text('diagnostic mutation')
            self.assertEqual((target / 'godot/mutable.gd').read_text(), 'original script')
            self.assertEqual((staged / 'qualification/rapier_adversarial/fixture.gd').read_text(), 'fixture snapshot')
            for name in lab.runtime_paths():
                self.assertEqual((staged / name).read_bytes(), (target / 'godot' / name).read_bytes())

    def test_frame_drains_cannot_be_hidden_or_omitted(self):
        v = valid(); v[0]['timing']['process_frame_drains'] = 1
        self.assertIn('undeclared_frame_drains', lab.evaluate(*v, POLICY)['errors'])
        v = valid(); v[3].update(lifecycle_drain_world_boundaries=True, allow_frame_drains=True)
        v[0]['configuration'] = v[3].copy()
        self.assertIn('missing_declared_frame_drains', lab.evaluate(*v, POLICY)['errors'])
        v[0]['timing'].update(process_frame_drains=1, process_frame_drain_usec=50, drain_physics_frame_opportunities=0)
        self.assertTrue(lab.evaluate(*v, POLICY)['expectation_met'])
        v[0]['timing']['process_frame_drain_usec'] = 3001
        self.assertIn('frame_drain_timing_contradiction', lab.evaluate(*v, POLICY)['errors'])

    def test_frame_drains_require_fixture_declaration(self):
        from types import SimpleNamespace
        args = SimpleNamespace(bodies=1, seed=42, adapter='direct', capacity=16, steps=None,
                               cases='oracle', suite='smoke', repeat=1, drain_world_boundaries=True)
        row = dict(id='oracle', lane='destruction', steps=3, minimum_steps=3, expected='pass')
        with self.assertRaisesRegex(ValueError, 'not declared'):
            lab.make_plan([row], args)
        row['allow_frame_drains'] = True
        self.assertIs(lab.make_plan([row], args)[0]['lifecycle_drain_world_boundaries'], True)

    def test_nonfinite_timeout_is_rejected_before_execution(self):
        for value in ('nan', 'inf'):
            with self.subTest(value=value), self.assertRaises(SystemExit) as raised:
                lab.main(['--godot', 'not-used', '--output', 'not-created', '--timeout', value])
            self.assertEqual(raised.exception.code, 2)

    def test_timeout_preserves_output(self):
        with tempfile.TemporaryDirectory(dir=str(lab.ROOT.parent)) as d:
            root = Path(d)
            r = lab.invoke([sys.executable, '-c', 'import time; print("deadline witness", flush=True); time.sleep(30)'], root, root / 'case', .2)
            self.assertTrue(r['timed_out'])
            self.assertNotEqual(r['returncode'], 0)
            self.assertIn('deadline witness', (root / 'case/process.log').read_text())
            self.assertTrue((root / 'case/process.json').is_file())

    def test_truncated_stream_prefix(self):
        with tempfile.TemporaryDirectory(dir=str(lab.ROOT.parent)) as d:
            p = Path(d) / 'samples.jsonl'
            p.write_text('{"step":1}\n{"step":')
            self.assertEqual(lab.load_jsonl(p), [{'step': 1}])
            self.assertTrue(p.read_text().endswith('{"step":'))

if __name__ == '__main__':
    unittest.main()
