"""Independent subprocess writers reproduce the all-ten raw-file collision."""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

import package as evaluator
from support import focused_driver

focus = focused_driver()
CASES = ('test_object_shard_m4_resilience', 'test_object_shard_m4_coupled_recovery')
NAME = 'inventory-000-owner-1-materials.bin'
WRITER = ('import hashlib,json,os; from pathlib import Path; '
          'p=Path(os.environ["CYBERSAND_TEST_ARTIFACT_DIR"])/"' + NAME + '"; '
          'p.parent.mkdir(parents=True,exist_ok=True); '
          'raw=os.environ["FIXTURE_BYTES"].encode(); p.write_bytes(raw); '
          'print(json.dumps({"retained":True,"path":str(p),"bytes":len(raw),'
          '"sha256":hashlib.sha256(raw).hexdigest()}))')


def write(environment, raw):
    result = subprocess.run([sys.executable, '-B', '-c', WRITER], check=True,
                            env={**environment, 'FIXTURE_BYTES': raw},
                            capture_output=True, text=True, timeout=30)
    return json.loads(result.stdout)


class RawInventoryCustody(unittest.TestCase):
    def test_shared_old_directory_overwrites_but_case_namespaces_preserve_both(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            shared = {**os.environ, 'CYBERSAND_TEST_ARTIFACT_DIR': str(root / 'before/inventory')}
            first = write(shared, 'first independently counted Wood bytes')
            second = write(shared, 'different coupled Wood bytes')
            self.assertEqual(first['path'], second['path'])
            self.assertNotEqual(hashlib.sha256(Path(first['path']).read_bytes()).hexdigest(), first['sha256'])
            output = root / 'after'
            base = {**os.environ, 'CYBERSAND_TEST_ARTIFACT_DIR': 'inherited-unused-directory'}
            receipts = []
            for name, raw in zip(CASES, ('first independently counted Wood bytes', 'different coupled Wood bytes')):
                environment = focus.case_environment(base, output, name)
                receipts.append(write(environment, raw))
                self.assertEqual(base['CYBERSAND_TEST_ARTIFACT_DIR'], 'inherited-unused-directory')
            self.assertNotEqual(receipts[0]['path'], receipts[1]['path'])
            for name, receipt in zip(CASES, receipts):
                identity = focus.inventory_files({'nested': [receipt, receipt]}, output, name)
                self.assertEqual(identity, {'inventory/' + name + '/' + NAME:
                                            {'bytes': receipt['bytes'], 'sha256': receipt['sha256']}})
            with self.assertRaisesRegex(Exception, 'previous case inventory'):
                focus.case_environment(base, output, CASES[0])

    def test_relocated_copy_binds_raw_bytes_without_original_absolute_paths(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary); original = root / 'original'; copied = root / 'Owner (new) Ω'
            environment = focus.case_environment(os.environ, original, CASES[0])
            receipt = write(environment, 'actual retained material sample')
            # Some final census assertions do not embed their raw receipt;
            # those raw files are still included in the complete byte census.
            extra = Path(environment['CYBERSAND_TEST_ARTIFACT_DIR']) / 'inventory-001-grid-u8.bin'
            extra.write_bytes(b'additional raw census')
            expected = focus.inventory_files(receipt, original, CASES[0])
            shutil.copytree(original, copied)
            shutil.rmtree(original)
            self.assertFalse(Path(receipt['path']).exists())
            self.assertEqual(focus.inventory_files(receipt, copied, CASES[0]), expected)
            self.assertEqual(set(evaluator.file_map(copied)), set(expected))
            windows_receipt = {**receipt, 'path': 'D:\\old-host\\inventory\\' + CASES[0] + '\\' + NAME}
            self.assertEqual(focus.inventory_files(windows_receipt, copied, CASES[0]), expected)
            (copied / 'inventory' / CASES[0] / NAME).write_bytes(b'replaced or overwritten')
            with self.assertRaisesRegex(Exception, 'raw inventory differs'):
                focus.inventory_files(receipt, copied, CASES[0])

    def test_foreign_case_missing_bytes_and_conflicting_receipts_are_refused(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            receipt = write(focus.case_environment(os.environ, root, CASES[0]), 'one real raw sample')
            with self.assertRaisesRegex(Exception, 'another case or namespace'):
                focus.inventory_files(receipt, root, CASES[1])
            with self.assertRaisesRegex(Exception, 'Conflicting'):
                focus.inventory_files([receipt, {**receipt, 'bytes': receipt['bytes'] + 1}], root, CASES[0])
            Path(receipt['path']).unlink()
            with self.assertRaisesRegex(Exception, 'raw inventory differs'):
                focus.inventory_files(receipt, root, CASES[0])


if __name__ == '__main__':
    unittest.main()
