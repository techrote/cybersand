#!/usr/bin/env python3
"""Actual Windows controls for bounded compiler-descendant joining and refusal."""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import unittest
from unittest import mock
import run_msvc


@unittest.skipUnless(os.name == 'nt', 'Requires actual Windows Job objects')
class ActualCompilerProcessControls(unittest.TestCase):
    output: Path

    def exercise(self, name, delay, exit_code, grace):
        folder = self.output / name
        folder.mkdir(parents=True, exist_ok=False)
        outsider = subprocess.Popen([sys.executable, '-c', 'import time;time.sleep(60)'])
        command = [sys.executable, '-c',
            'import subprocess,sys;subprocess.Popen([sys.executable,"-c",'
            + repr('import time;time.sleep(' + str(delay) + ')')
            + ']);sys.exit(' + str(exit_code) + ')']
        job = run_msvc.windows_job_with_diagnostics(folder, grace)
        record = folder / 'process-owner.json'
        try:
            with mock.patch.object(run_msvc.owner, '_WindowsJob', job):
                if exit_code == 0 and delay > grace:
                    with self.assertRaises(run_msvc.owner.CampaignRetirementError):
                        run_msvc.owner.run_campaign(command, cwd=folder, timeout=20, record_path=record)
                else:
                    result = run_msvc.owner.run_campaign(command, cwd=folder, timeout=20, record_path=record)
                    self.assertEqual(result.returncode, exit_code)
            value = json.loads(record.read_text())
            self.assertTrue(value['retired'], 'Exact retained process handles must prove retirement')
            self.assertEqual(value['parent_left_descendants'], delay > grace or exit_code != 0)
            self.assertIsNone(outsider.poll(), 'Unrelated process must survive every cleanup path')
            if exit_code == 0:
                drain = json.loads((folder / 'natural-descendant-drain.json').read_text())
                self.assertEqual(drain['active_after'] == 0, delay < grace)
            else:
                self.assertFalse((folder / 'natural-descendant-drain.json').exists())
        finally:
            outsider.kill()
            outsider.wait(timeout=10)

    def test_natural_child_completion_is_joined(self):
        self.exercise('natural-completion', .5, 0, 3)

    def test_success_with_surviving_child_still_refuses(self):
        self.exercise('surviving-child-refusal', 30, 0, .2)

    def test_original_nonzero_is_preserved(self):
        self.exercise('original-failure', 30, 7, .2)

    def test_negative_windows_status_is_not_success(self):
        folder = self.output / 'signed-status'
        folder.mkdir(parents=True, exist_ok=False)
        with mock.patch.object(run_msvc.owner, '_WindowsJob', run_msvc.windows_job_with_diagnostics(folder, .2)):
            result = run_msvc.owner.run_campaign(
                [os.environ['COMSPEC'], '/d', '/c', 'exit /b -1073741571'],
                cwd=folder, timeout=20, record_path=folder / 'process-owner.json')
        self.assertEqual(result.returncode & 0xffffffff, 0xc00000fd)
        self.assertNotEqual(result.returncode, 0)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if os.name != 'nt':
        raise RuntimeError('These controls must execute on Windows; a skip cannot qualify the gate')
    args.output.mkdir(parents=True, exist_ok=False)
    ActualCompilerProcessControls.output = args.output.resolve()
    result = unittest.TextTestRunner(verbosity=2).run(
        unittest.defaultTestLoader.loadTestsFromTestCase(ActualCompilerProcessControls))
    receipt = {'schema':'cybersand.rapier-production.msvc-process-controls.v1',
        'ok':result.wasSuccessful() and result.testsRun == 4 and not result.skipped,
        'tests':result.testsRun, 'failures':len(result.failures), 'errors':len(result.errors),
        'scope':'Actual owned Windows processes; no native simulation or physical acceptance claim'}
    (args.output / 'controls.json').write_text(json.dumps(receipt, indent=2) + '\n')
    return 0 if receipt['ok'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
