"""Sensitivity checks using disposable copies; original archives never modified."""
import json
import os
from pathlib import Path
import tempfile
import unittest
import zipfile

from verify_lifecycle_receipts import ARCHIVES, compare, digest


class ReadbackTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.b = Path(os.environ['LIFECYCLE_BASELINE_ZIP'])
        cls.c = Path(os.environ['LIFECYCLE_CANDIDATE_ZIP'])

    def mutate(self, change, arm='candidate'):
        source = self.c if arm == 'candidate' else self.b
        with tempfile.TemporaryDirectory() as folder:
            target = Path(folder) / 'control.zip'
            with zipfile.ZipFile(source) as z:
                data = {n: z.read(n) for n in z.namelist()}
            receipt = json.loads(data['processes/receipt.json'])
            change(receipt, data)
            data['processes/receipt.json'] = json.dumps(receipt).encode()
            with zipfile.ZipFile(target, 'w') as z:
                for name, payload in data.items():
                    z.writestr(name, payload)
            digests = dict(ARCHIVES)
            digests[arm] = digest(target.read_bytes())
            with self.assertRaises((ValueError, KeyError)):
                compare(target if arm == 'baseline' else self.b, target if arm == 'candidate' else self.c, digests)

    def test_real_evidence(self):
        report = compare(self.b, self.c)
        self.assertTrue(report['evidence_valid'])
        self.assertFalse(report['qualified'])
        self.assertEqual([a['access_violations'] for a in report['arms']], [2, 2])
        self.assertEqual([a['passes'] for a in report['arms']], [10, 10])

    def test_missing_process(self):
        self.mutate(lambda r, d: r['rows'].pop())

    def test_duplicate_process(self):
        self.mutate(lambda r, d: r['rows'][1].update(number=1))

    def test_false_pass(self):
        self.mutate(lambda r, d: r['rows'][8].update(passed=True))

    def test_false_aggregate(self):
        self.mutate(lambda r, d: r.update(natural_passes=12))

    def test_bad_exit_hex(self):
        self.mutate(lambda r, d: r['rows'][8].update(process_exit_hex='0x00000000'))

    def test_bad_raw_log(self):
        self.mutate(lambda r, d: d.update({'processes/process-01/test_liquid_desktop_default_host.log': b'changed'}))

    def test_wrong_base(self):
        self.mutate(lambda r, d: r.update(base_commit='0' * 40))

    def test_runtime_mismatch(self):
        self.mutate(lambda r, d: r['runtime']['cybersand_runtime'].update(sha256='0' * 64))

    def test_unregistered_overlay(self):
        self.mutate(lambda r, d: r['tested_inputs'].update({'extra.gd': '0' * 64}))

    def test_false_natural_exit(self):
        self.mutate(lambda r, d: r['rows'][0]['process'].update(natural_completion=False))

    def test_wrong_archive_digest(self):
        with self.assertRaisesRegex(ValueError, 'archive digest mismatch'):
            compare(self.c, self.b)


if __name__ == '__main__':
    unittest.main()
