#!/usr/bin/env python3
"""Real Windows sibling cleanup after two injected admitted-handle read failures.

The children are owned test Python processes. A separate kill-on-close Job is
only a test fallback; the assertion observes the held-reader cleanup itself.
No Godot, Rapier, material or physical-owner qualification is implied.
"""
from __future__ import annotations

import json
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest

import strata3_cold_launcher as cold
import strata_process_metrics as metrics

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'pubpres_playability_build'))
from process_owner import OwnedProcess


@unittest.skipUnless(sys.platform == 'win32', 'Actual Windows process lifetime APIs required')
class ActualWindowsCleanup(unittest.TestCase):
    def test_two_unreadable_admitted_children_do_not_strand_third_sibling(self):
        with tempfile.TemporaryDirectory(prefix='ObjectShard owned cleanup ') as temporary:
            folder = Path(temporary)
            child_code = 'import time; time.sleep(120)'
            root_code = ('import json,subprocess,sys,time; '
                         'children=[subprocess.Popen([sys.executable,"-c",sys.argv[2]]) for _ in range(3)]; '
                         'open(sys.argv[1],"w").write(json.dumps([p.pid for p in children])); time.sleep(120)')
            inventory = folder / 'children.json'
            owner = reader = tree = None
            original_times = None
            with (folder / 'child.log').open('wb') as output:
                try:
                    owner = OwnedProcess([sys.executable, '-c', root_code, str(inventory), child_code],
                                         cwd=folder, stdout=output, stderr=subprocess.STDOUT)
                    reader = cold.lifetime_reader(metrics)
                    tree = metrics.ProcessTree(owner.process.pid, time.monotonic())
                    tree.reader = reader
                    deadline = time.monotonic() + 15
                    expected = set()
                    while time.monotonic() < deadline:
                        cold.sample_lifetimes(tree, reader)
                        if inventory.exists():
                            try:
                                expected = set(json.loads(inventory.read_text()))
                            except json.JSONDecodeError:
                                pass
                        admitted = {pid for pid, _ in tree.latest}
                        if len(expected) == 3 and expected | {owner.process.pid} == admitted:
                            break
                        time.sleep(0.05)
                    self.assertEqual(len(expected), 3)
                    self.assertEqual({pid for pid, _ in tree.latest}, expected | {owner.process.pid})
                    self.assertEqual(tree.errors, [])
                    children = sorted(key for key in reader.held if key[0] in expected)
                    failed_handles = {reader.held[key][0] for key in children[:2]}
                    original_times = reader.times

                    def failed_readback(handle):
                        if handle in failed_handles:
                            raise OSError('injected admitted lifetime readback failure')
                        return original_times(handle)

                    reader.times = failed_readback
                    with self.assertRaises(RuntimeError) as caught:
                        cold.kill_owned_tree(owner.process, reader, tree)
                    for pid, start in children[:2]:
                        self.assertIn('pid=' + str(pid) + ', start=' + str(start), str(caught.exception))
                    with self.assertRaises(OSError):
                        reader.final_rows()
                    reader.times = original_times
                    deadline = time.monotonic() + 10
                    while True:
                        rows = {(row['pid'], row['start_id']): row for row in reader.final_rows()}
                        if rows[children[2]]['exited'] or time.monotonic() >= deadline:
                            break
                        time.sleep(0.02)
                    self.assertTrue(rows[children[2]]['exited'], 'Independent sibling was stranded')
                    self.assertEqual(rows[children[2]]['exit_code'], 124)
                    self.assertTrue(all(not rows[key]['exited'] for key in children[:2]),
                                    'A failed readback must not gain unchecked termination authority')
                    cold.kill_owned_tree(owner.process, reader, tree)
                    deadline = time.monotonic() + 10
                    while True:
                        final_rows = reader.final_rows()
                        if all(row['exited'] for row in final_rows) or time.monotonic() >= deadline:
                            break
                        time.sleep(0.02)
                    self.assertEqual(len(final_rows), 4)
                    self.assertTrue(all(row['exited'] for row in final_rows))
                    print(json.dumps({'schema': 'objectshard-owned-cleanup-windows-v1',
                                      'actual_windows_processes': 4,
                                      'injected_admitted_readback_failures': 2,
                                      'unaffected_sibling_retired': True,
                                      'strict_final_rows_refused_during_fault': True,
                                      'all_admitted_processes_retired_after_readback_recovery': True,
                                      'status': 'passed', 'final_rows': final_rows}), flush=True)
                finally:
                    try:
                        if reader is not None:
                            if original_times is not None:
                                reader.times = original_times
                            try:
                                if owner is not None:
                                    cold.kill_owned_tree(owner.process, reader, tree)
                            finally:
                                reader.close()
                    finally:
                        if owner is not None:
                            owner.close()


if __name__ == '__main__':
    if '--require-windows' in sys.argv:
        sys.argv.remove('--require-windows')
        if sys.platform != 'win32':
            raise SystemExit('Actual Windows process lifetime APIs are required')
    unittest.main()
