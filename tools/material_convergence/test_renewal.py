"""Source, actual execution and downloaded bytes remain mandatory."""
from copy import deepcopy
import hashlib
from pathlib import Path
import tempfile
import unittest
import zipfile
import renewal as subject

SOURCE = 'a' * 40


def snapshot(allocation=1, conclusion='success', executed='success'):
    name = f'megaflora-performance-001-amd-renewal-{allocation}-{SOURCE}-123-1'
    return {'run': {'id': 123, 'run_attempt': 1, 'head_sha': SOURCE},
        'jobs_endpoint': '/repos/techrote/cybersand/actions/runs/123/attempts/1/jobs',
        'jobs': {'total_count': 1, 'jobs': [{'id': 456, 'run_id': 123, 'run_attempt': 1,
            'head_sha': SOURCE, 'status': 'completed', 'conclusion': conclusion,
            'name': f'Source-bound AMD ordinary and mature-rest renewal {allocation}',
            'steps': [{'name': 'Record actual host before native execution', 'status': 'completed', 'conclusion': 'success'},
                      {'name': 'Execute both unchanged AMD populations', 'status': 'completed', 'conclusion': executed}]}]},
        'artifacts': {'total_count': 1, 'artifacts': [{'id': 789, 'name': name,
            'digest': 'sha256:' + 'b' * 64, 'size_in_bytes': 1024, 'expired': False,
            'workflow_run': {'id': 123, 'head_sha': SOURCE}}]}}


class RenewalCustody(unittest.TestCase):
    def test_actual_successful_population_and_exact_producer(self):
        value = subject.producer(snapshot(), SOURCE, 1)
        self.assertEqual('passed', value['status'])
        self.assertEqual(789, value['artifacts'][0]['id'])
        for conclusion, executed in (('success', 'skipped'), ('failure', 'success'), ('cancelled', 'cancelled')):
            with self.subTest(conclusion=conclusion, executed=executed), self.assertRaises(ValueError):
                subject.producer(snapshot(conclusion=conclusion, executed=executed), SOURCE, 1)

    def test_stale_source_missing_digest_expired_and_partial_metadata(self):
        variants = []
        stale = snapshot(); stale['run']['head_sha'] = 'c' * 40; variants.append(stale)
        absent = snapshot(); absent['artifacts']['artifacts'][0]['digest'] = None; variants.append(absent)
        expired = snapshot(); expired['artifacts']['artifacts'][0]['expired'] = True; variants.append(expired)
        partial = snapshot(); partial['jobs']['total_count'] = 2; variants.append(partial)
        wrong = snapshot(); wrong['jobs']['jobs'][0]['run_id'] = 999; variants.append(wrong)
        for value in variants:
            with self.subTest(value=value), self.assertRaises(ValueError): subject.producer(value, SOURCE, 1)

    def test_allocation_identity(self):
        for value in (True, 0, 5, '1', 2):
            with self.subTest(value=value), self.assertRaises(ValueError): subject.producer(snapshot(), SOURCE, value)

    def test_complete_host_identity(self):
        value = {'schema': 'cybersand.material-closure-004.amd-host.v1', 'source_commit': SOURCE,
            'run_id': 123, 'run_attempt': 1, 'allocation': 1, 'supported_host': True,
            'original_contracts_changed': False, 'hardware': {'cpu_model': 'AMD EPYC 7763 64-Core Processor',
                'logical_cpus': 4, 'affinity': [0, 1, 2, 3], 'machine': 'x86_64'}}
        self.assertEqual(value['hardware'], subject.validate_screen(value, SOURCE, snapshot()['run'], 1))
        variants = []
        for key, replacement in (('cpu_model', 'Intel Xeon'), ('logical_cpus', 2),
                                  ('affinity', [0, 1, 1, 2]), ('machine', 'aarch64')):
            changed = deepcopy(value); changed['hardware'][key] = replacement; variants.append(changed)
        variants += [value | {'source_commit': 'd' * 40}, value | {'run_attempt': 2},
                     value | {'supported_host': False}, value | {'original_contracts_changed': True}]
        for changed in variants:
            with self.subTest(value=changed), self.assertRaises(ValueError):
                subject.validate_screen(changed, SOURCE, snapshot()['run'], 1)

    def archive(self, root, entries):
        path = root / 'producer.zip'
        with zipfile.ZipFile(path, 'w', zipfile.ZIP_DEFLATED) as zipped:
            for name, raw in entries: zipped.writestr(name, raw)
        return path, {'size_in_bytes': path.stat().st_size,
                      'digest': 'sha256:' + hashlib.sha256(path.read_bytes()).hexdigest()}

    def test_real_archive_bytes_before_extraction(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            path, expected = self.archive(root, [('host-screen.json', '{}\n'), ('mature/report.json', '{}\n')])
            self.assertEqual(2, subject.unpack(path, root / 'fresh', expected)['members'])
            self.assertEqual('{}\n', (root / 'fresh/mature/report.json').read_text())
            with self.assertRaises(ValueError): subject.unpack(path, root / 'another', expected | {'digest': 'sha256:' + 'f' * 64})
            self.assertFalse((root / 'another').exists())
            with self.assertRaises(ValueError): subject.unpack(path, root / 'fresh', expected)

    def test_ambiguous_or_escaping_members_refuse_before_writes(self):
        for entries in ([('same.json', '{}'), ('same.json', '{}')], [('../outside', 'x')], [('/absolute', 'x')]):
            with self.subTest(entries=entries), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary)
                path, expected = self.archive(root, entries)
                with self.assertRaises(ValueError): subject.unpack(path, root / 'fresh', expected)
                self.assertFalse((root / 'fresh').exists())


if __name__ == '__main__': unittest.main()
