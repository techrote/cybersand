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
    q = {'id': 'oracle', 'bodies': 1, 'seed': 42, 'steps': 3, 'adapter': 'direct', 'capacity': 16, 'expected': 'pass'}
    s = [{'step': n, 'finite': True, 'step_usec': 100} for n in (1, 2, 3)]
    r = {'schema': 'cybersand.rapier-adversarial.receipt.v1', 'case': 'oracle', 'configuration': q.copy(), 'completed': True, 'steps_completed': 3, 'semantic_steps': 3, 'checks': [{'code': 'witness', 'passed': True}], 'failures': 0, 'resource_accounting': {'created': 1, 'removed': 1, 'live_bodies': 0, 'live_joints': 0}, 'timing': {'loop_usec': 3000}, 'metrics': {}}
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
    r['cost_usec'] = dict.fromkeys(('create', 'destroy', 'teardown', 'reconstruction', 'create_max', 'destroy_max', 'teardown_max', 'reconstruction_max'), 100)
    return r, s, {'timed_out': False, 'returncode': 0}, q

class EvidenceTests(unittest.TestCase):
    def evaluate(self, values, **kwargs):
        return lab.evaluate(*values, POLICY, **kwargs)

    def test_positive(self):
        self.assertEqual(self.evaluate(valid())['outcome'], 'PASS')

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
        v = valid(); v[3].update(expected='fail', expected_failure_codes=['no_motion'])
        self.assertEqual(self.evaluate(v)['disposition'], 'CONTROL_MISSED')
        v[0]['checks'] = [{'code': 'wrong_failure', 'passed': False}]
        v[0]['physics_outcome'] = 'FAIL'
        v[0]['failures'] = 1; v[2]['returncode'] = 1
        self.assertEqual(self.evaluate(v)['disposition'], 'CONTROL_INVALID')
        v[0]['checks'][0]['code'] = 'no_motion'
        self.assertEqual(self.evaluate(v)['disposition'], 'CONTROL_DETECTED')
        self.assertEqual(self.evaluate(v)['outcome'], 'FAIL')

    def test_control_cannot_hide_other_failure(self):
        v = valid(); v[3].update(expected='fail', expected_failure_codes=['no_motion'])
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
        v = valid(); v[3]['warmup'] = 3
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

class ProcessTests(unittest.TestCase):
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
