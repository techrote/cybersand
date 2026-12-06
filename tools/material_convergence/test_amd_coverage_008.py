import copy
import importlib.util
from pathlib import Path
import tempfile
import unittest

SPEC = importlib.util.spec_from_file_location('amd_coverage_008', Path(__file__).with_name('amd_coverage_008.py'))
subject = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(subject)


def environment():
    return {'GITHUB_REPOSITORY': 'techrote/cybersand', 'GITHUB_REF': 'refs/heads/' + subject.BRANCH,
            'GITHUB_EVENT_NAME': 'push', 'GITHUB_WORKFLOW_REF': 'techrote/cybersand/' + subject.WORKFLOW + '@refs/heads/' + subject.BRANCH,
            'GITHUB_SHA': 'a' * 40, 'GITHUB_RUN_ID': '123456', 'GITHUB_RUN_ATTEMPT': '1'}


def hardware(model='AMD EPYC 7763 64-Core Processor'):
    return {'cpu_model': model, 'machine': 'x86_64', 'logical_cpus': 4, 'affinity': [0, 1, 2, 3]}


def rows():
    return [{'allocation': n, 'hardware': hardware(model), 'supported_host': True, 'status': 'passed'}
            for n, model in enumerate((*subject.TARGET_MODELS, 'AMD EPYC 7763 64-Core Processor', 'AMD EPYC 7763 64-Core Processor'), 1)]


class ProspectiveCoverageRefusals(unittest.TestCase):
    def test_rerun_and_spoofed_frozen_source_are_refused(self):
        subject.context(environment(), 'a' * 40)
        for key, value in (('GITHUB_RUN_ATTEMPT', '2'), ('GITHUB_SHA', subject.SOURCE),
                           ('GITHUB_EVENT_NAME', 'workflow_dispatch'), ('GITHUB_REF', 'refs/heads/main'),
                           ('GITHUB_WORKFLOW_REF', 'another/workflow@ref')):
            env = environment(); env[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                subject.context(env, 'a' * 40)

    def test_frozen_request_source_driver_population_and_gates_cannot_change(self):
        value = subject.request_template(subject.ROOT)
        subject.validate_request(value, copy.deepcopy(value))
        for key, altered in (('source_commit', 'b' * 40), ('allocations', [1, 2, 3]),
                             ('maximum_attempts', 2), ('maximum_attempts', True), ('replacement_draws_allowed', True),
                             ('execute_every_supported_amd_host', False), ('mature_population_repeated', True)):
            candidate = copy.deepcopy(value); candidate[key] = altered
            with self.subTest(key=key), self.assertRaises(ValueError): subject.validate_request(candidate, value)
        for key, altered in (('native_processes', 72), ('median_floor', .94), ('p99_ceiling', 1.11), ('repeats', 2)):
            candidate = copy.deepcopy(value); candidate['ordinary'][key] = altered
            with self.subTest(key=key), self.assertRaises(ValueError): subject.validate_request(candidate, value)
        candidate = copy.deepcopy(value)
        candidate['source_inputs_sha256']['tools/material_convergence/amd_renewal.py'] = '0' * 64
        with self.assertRaises(ValueError): subject.validate_request(candidate, value)
        candidate = copy.deepcopy(value); candidate['control_native_inputs_sha256'] = {}
        with self.assertRaises(ValueError): subject.validate_request(candidate, value)

    def test_existing_7763_executes_without_being_target_model(self):
        screen = subject.screen({'source_commit': subject.SOURCE}, hardware(), 1)
        self.assertTrue(screen['supported_host'])
        self.assertFalse(screen['target_model'])
        for allocation in (0, 5, True, None):
            with self.subTest(allocation=allocation), self.assertRaises(ValueError):
                subject.screen({}, hardware(), allocation)

    def test_supported_failure_blocks_even_when_both_target_models_pass(self):
        value = rows(); value[2]['status'] = 'failed'
        result = subject.cohort_status(value)
        self.assertEqual('failed', result['status'])
        self.assertEqual([3], result['supported_failures'])
        self.assertEqual([], result['missing_models'])
        self.assertFalse(result['historical_failures_replaced'])

    def test_no_model_coverage_is_inferred_from_intel_or_7763(self):
        value = rows()
        value[0].update(hardware=hardware('Intel Xeon'), supported_host=False, status='unsupported-host-screen-only')
        value[1]['hardware'] = hardware()
        result = subject.cohort_status(value)
        self.assertEqual('incomplete-model-coverage', result['status'])
        self.assertEqual(list(subject.TARGET_MODELS), result['missing_models'])
        value[0]['status'] = 'passed'
        with self.assertRaises(ValueError): subject.cohort_status(value)

    def test_supported_host_cannot_be_relabelled_or_dropped(self):
        value = rows(); value[0].update(supported_host=False, status='unsupported-host-screen-only')
        with self.assertRaises(ValueError): subject.cohort_status(value)
        with self.assertRaises(ValueError): subject.cohort_status(rows()[:-1])
        value = rows(); value[-1]['allocation'] = 3
        with self.assertRaises(ValueError): subject.cohort_status(value)

    def test_zero_exit_does_not_override_tail_or_incomplete_reduction(self):
        self.assertEqual('passed', subject.outcome({'returncode': 0}, {'registered_performance_eligible': True}))
        for process, reduced in (({'returncode': 0}, {'registered_performance_eligible': False}),
                                 ({'returncode': 1}, {'registered_performance_eligible': True}),
                                 ({'returncode': 0, 'timed_out': True}, {'registered_performance_eligible': True}),
                                 ({'returncode': 0}, {})):
            self.assertEqual('failed', subject.outcome(process, reduced))

    def test_receipt_overwrite_is_refused(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'execution.json'
            subject.write(path, {'status': 'failed'})
            with self.assertRaises(ValueError): subject.write(path, {'status': 'passed'})


if __name__ == '__main__':
    unittest.main()
