"""Controls for the distinct final-source AMD mature-rest renewal."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock
import amd_mature_rest as subject


class AMDOriginalPopulation(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.addCleanup(self.temporary.cleanup)
        self.plan = subject.sha((subject.ROOT / subject.PLAN).read_bytes())

    def request(self, allocation=1):
        return {'schema': 'cybersand.material-closure-003.amd-mature-rest.request.v1',
                'protocol': subject.PROTOCOL, 'allocation': allocation, 'prior_receipts': []}

    def hardware(self, cpu='Intel(R) Xeon(R) 6975P-C'):
        return {'cpu_model': cpu, 'machine': 'x86_64', 'logical_cpus': 4, 'affinity': [0, 1, 2, 3]}

    def prior(self, index=1, cpu='Intel(R) Xeon(R) 6975P-C', **changes):
        hardware = self.hardware(cpu)
        value = {'schema': 'cybersand.material-closure-003.amd-mature-rest.receipt.v1',
                 'protocol': subject.PROTOCOL, 'allocation': index, 'maximum_allocations': 4,
                 'plan_sha256': self.plan, 'candidate_source': subject.SOURCE,
                 'botanical_control': subject.CONTROL, 'hardware': hardware,
                 'run_id': 100 + index, 'run_attempt': 1, 'execution_source': str(index) * 40,
                 **subject.classify(hardware, index), **changes}
        path = subject.PREFIX + f'allocation-{index:02d}.json'
        target = self.root / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(json.dumps(value) + '\n')
        return {'path': path, 'sha256': subject.sha(target.read_bytes())}

    def test_preregistered_exact_source_and_original_population(self):
        actual = json.loads((subject.ROOT / subject.PLAN).read_text())
        self.assertEqual(subject.expected_plan(), actual)
        self.assertEqual([1, 2, 4, 6], actual['workers'])
        self.assertEqual((49152, 32768, 600, 1800, 210), tuple(actual[k] for k in
                         ('planned_ticks', 'cut_before_tick', 'native_budget_seconds',
                          'native_process_watchdog_seconds', 'job_watchdog_minutes')))

    def test_first_request(self):
        self.assertEqual(1, subject.validate_request(self.request(), self.root, self.plan))

    def test_four_allocation_cap_and_boolean_refusal(self):
        for value in (0, 5, True, '1'):
            with self.subTest(value=value), self.assertRaises(ValueError):
                subject.validate_request(self.request(value), self.root, self.plan)

    def test_extra_override_fields_are_refused(self):
        for field in ('candidate_source', 'native_budget_seconds', 'workers'):
            r = self.request()
            r[field] = 'changed'
            with self.subTest(field=field), self.assertRaises(ValueError):
                subject.validate_request(r, self.root, self.plan)

    def test_missing_prior_and_changed_bytes_are_refused(self):
        with self.assertRaises(ValueError):
            subject.validate_request(self.request(2), self.root, self.plan)
        r = self.request(2)
        r['prior_receipts'] = [self.prior()]
        self.assertEqual(2, subject.validate_request(r, self.root, self.plan))
        (self.root / r['prior_receipts'][0]['path']).write_text('{}')
        with self.assertRaises(ValueError):
            subject.validate_request(r, self.root, self.plan)

    def test_stop_after_first_amd_host_regardless_of_outcome(self):
        r = self.request(2)
        r['prior_receipts'] = [self.prior(cpu='AMD EPYC 9V74 80-Core Processor')]
        with self.assertRaises(ValueError):
            subject.validate_request(r, self.root, self.plan)

    def test_unsupported_receipts_cannot_relabel_a_supported_host(self):
        r = self.request(2)
        r['prior_receipts'] = [self.prior(cpu='AMD EPYC 7763 64-Core Processor',
                                         supported_host=False, status='unsupported-host', stop_after_this_allocation=False)]
        with self.assertRaises(ValueError):
            subject.validate_request(r, self.root, self.plan)

    def test_wrong_source_plan_schema_attempt_and_missing_cpu_are_refused(self):
        for change in ({'candidate_source': 'a' * 40}, {'plan_sha256': 'b' * 64},
                       {'schema': 'unknown'}, {'run_attempt': 2}, {'hardware': {}}):
            r = self.request(2)
            r['prior_receipts'] = [self.prior(**change)]
            with self.subTest(change=change), self.assertRaises(ValueError):
                subject.validate_request(r, self.root, self.plan)

    def test_one_allocation_cannot_be_counted_twice(self):
        r = self.request(3)
        r['prior_receipts'] = [self.prior(1), self.prior(2, run_id=101)]
        with self.assertRaises(ValueError):
            subject.validate_request(r, self.root, self.plan)

    def test_amd_family_and_worker_support_are_explicit(self):
        for cpu in ('AMD EPYC 7763 64-Core Processor', 'AMD EPYC 9V74 80-Core Processor',
                    'AMD EPYC 9V45 96-Core Processor', 'AMD Ryzen 5 5600X 6-Core Processor'):
            self.assertTrue(subject.classify(self.hardware(cpu), 1)['supported_host'])
        for changes in ({'cpu_model': 'Intel Xeon'}, {'machine': 'aarch64'},
                        {'logical_cpus': 2}, {'affinity': [0, 1, 2]}, {'affinity': [0, 1, 2, 2]}):
            self.assertFalse(subject.classify({**self.hardware('AMD EPYC'), **changes}, 1)['supported_host'])

    def test_complete_unsupported_chain_stops_at_four(self):
        r = self.request(4)
        r['prior_receipts'] = [self.prior(i) for i in range(1, 4)]
        self.assertEqual(4, subject.validate_request(r, self.root, self.plan))
        self.assertTrue(subject.classify(self.hardware(), 4)['stop_after_this_allocation'])

    def test_zero_producer_exit_without_report_is_refused_and_recorded(self):
        screen = self.root / 'screen.json'
        screen.write_text(json.dumps({'supported_host': True}))
        output = self.root / 'native'
        with mock.patch.object(subject, 'receipt', return_value={'supported_host': True}), \
             mock.patch.object(subject.subprocess, 'run', return_value=mock.Mock(returncode=0)):
            with self.assertRaisesRegex(ValueError, 'omitted its original report'):
                subject.execute_original(screen, self.root / 'request.json', output)
        actual = json.loads((self.root / 'execution-result.json').read_text())
        self.assertEqual('original-report-validation-failed', actual['status'])
        self.assertEqual(0, actual['returncode'])
        self.assertIn('omitted its original report', actual['error'])

    def test_nonzero_producer_exit_without_report_retains_failure(self):
        screen = self.root / 'screen.json'
        screen.write_text(json.dumps({'supported_host': True}))
        with mock.patch.object(subject, 'receipt', return_value={'supported_host': True}), \
             mock.patch.object(subject.subprocess, 'run', return_value=mock.Mock(returncode=1)):
            self.assertEqual(1, subject.execute_original(screen, self.root / 'request.json', self.root / 'native'))
        self.assertEqual('original-population-failed',
                         json.loads((self.root / 'execution-result.json').read_text())['status'])


if __name__ == '__main__':
    unittest.main()
