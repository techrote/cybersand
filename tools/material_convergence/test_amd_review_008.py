import copy
import importlib.util
from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[2]
READER = ROOT / 'docs/operations/megaflora/definitive-completion-008/independent-review/reduce-amd-cohort008.py'
SPEC = importlib.util.spec_from_file_location('amd_review_008', READER)
subject = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(subject)
SOURCE = 'a' * 40


def cohort():
    return [{'allocation': n, 'status': 'passed' if n == 1 else 'unsupported-host-screen-only',
             'host_screen': {'hardware': {
                 'cpu_model': 'AMD EPYC 7763 64-Core Processor' if n == 1 else 'Intel Xeon',
                 'logical_cpus': 4, 'affinity': [0, 1, 2, 3]}}} for n in range(1, 5)]


def mature_report():
    return {'source_inputs': {'candidate': {'commit': SOURCE}},
            'hardware': {'cpu_model': 'AMD EPYC 7763 64-Core Processor'},
            'groups': [{'case': 'botanical-rested-cut-recovery-2048x1024',
                        'workers': 1, 'qualified_comparison': True,
                        'speedups': {'rest_nonwrap': {'comparable': True,
                            'control_ticks_per_second': [100, 100],
                            'candidate_ticks_per_second': [110, 110],
                            'candidate_over_control': 1.1}}}]}


class OriginalAmdGateTests(unittest.TestCase):
    def test_actual_7763_is_required_and_every_supported_failure_survives(self):
        self.assertEqual(('passed', 1), subject.cohort_status(cohort()))
        value = cohort(); value[0]['host_screen']['hardware']['cpu_model'] = 'AMD EPYC 9V74'
        self.assertEqual(('incomplete', 0), subject.cohort_status(value))
        value = cohort(); value[0]['host_screen']['hardware']['logical_cpus'] = 8
        self.assertEqual(('incomplete', 0), subject.cohort_status(value))
        value = cohort(); value[2]['status'] = 'failed'
        self.assertEqual(('failed', 1), subject.cohort_status(value))
        with self.assertRaises(ValueError): subject.cohort_status(cohort()[:-1])

    def test_original_mature_gate_rejects_low_missing_or_unauthenticated_rest(self):
        frozen = (ROOT / 'tools/material_convergence/publication.py').read_bytes()
        result = subject.registered_mature_screen(frozen, mature_report(), SOURCE)
        self.assertEqual('passed', result['result']['status'])
        self.assertFalse(result['runtime_publication_executed'])
        for mode in ('low-rest', 'missing-rest', 'forged-ratio', 'no-one-worker', 'additional-failure'):
            report = mature_report()
            group = report['groups'][0]
            phase = group['speedups']['rest_nonwrap']
            if mode == 'low-rest':
                phase.update(candidate_ticks_per_second=[94, 94], candidate_over_control=.94)
            if mode == 'missing-rest': group['speedups'] = {}
            if mode == 'forged-ratio': phase['candidate_over_control'] = 1.2
            if mode == 'no-one-worker': group['workers'] = 4
            if mode == 'additional-failure':
                extra = copy.deepcopy(group); extra['workers'] = 4
                extra['speedups']['rest_nonwrap'].update(candidate_ticks_per_second=[94, 94], candidate_over_control=.94)
                report['groups'].append(extra)
            with self.subTest(mode=mode):
                self.assertEqual('failed', subject.registered_mature_screen(frozen, report, SOURCE)['result']['status'])
        with self.assertRaises(ValueError):
            subject.registered_mature_screen(frozen, mature_report(), 'b' * 40)


if __name__ == '__main__':
    unittest.main()
