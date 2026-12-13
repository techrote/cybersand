#!/usr/bin/env python3
"""Portable selection/absence tests; native Win32 ABI is covered by --smoke."""
from __future__ import annotations

import copy
import json
import os
from pathlib import Path
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import rapier_child_memory as memory

ENGINE = r'C:\pinned\Godot_v4.7-stable_win64.exe'
WRAPPER = r'C:\pinned\Godot_v4.7-stable_win64_console.exe'


def process(pid, image=ENGINE, birth=110, working_set=50_000_000):
    return {'status': 'ok', 'pid': pid, 'image': image, 'creation_filetime': birth,
            'working_set_bytes': working_set, 'peak_working_set_bytes': working_set + 1000}


class FakeBackend:
    def __init__(self):
        self.root = process(10, WRAPPER, 100, 2_000_000)
        self.parents = {10: 1, 20: 10, 999: 777}
        self.probes = {20: process(20), 999: process(999, r'C:\unrelated\private.exe')}
        self.inspected = []
        self.snapshots = 0

    def inspect_handle(self, handle, pid):
        assert handle == 1010 and pid == 10
        return copy.deepcopy(self.root)

    def inspect_pid(self, pid):
        self.inspected.append(pid)
        return copy.deepcopy(self.probes[pid])

    def snapshot(self):
        self.snapshots += 1
        return {'status': 'ok', 'processes': self.parents.copy(), 'capture_filetime': 200}


class SamplerTests(unittest.TestCase):
    def setUp(self):
        self.backend = FakeBackend()
        self.now = 0.0

    def sampler(self, **kwargs):
        return memory.WindowsMemorySampler(SimpleNamespace(pid=10, _handle=1010), ENGINE,
                                           backend=self.backend, clock=lambda: self.now, **kwargs)

    def test_separate_root_and_actual_descendant(self):
        row = self.sampler().sample()
        self.assertEqual(row['root']['working_set_bytes'], 2_000_000)
        self.assertEqual(row['engine']['working_set_bytes'], 50_000_000)
        self.assertEqual(row['engine']['pid'], 20)
        self.assertEqual(self.backend.inspected, [20])
        self.assertNotIn('unrelated', json.dumps(row))
        self.assertNotIn('999', json.dumps(row))

    def test_missing_child_is_not_launcher_memory(self):
        self.backend.parents.pop(20)
        row = self.sampler().sample()
        self.assertEqual(row['engine']['status'], 'missing_child')
        self.assertIsNone(row['engine']['working_set_bytes'])
        self.assertEqual(self.backend.inspected, [])

    def test_two_matching_descendants_are_ambiguous(self):
        self.backend.parents[21] = 10
        self.backend.probes[21] = process(21)
        row = self.sampler().sample()
        self.assertEqual(row['engine']['status'], 'ambiguous_child')
        self.assertEqual(row['engine']['candidate_count'], 2)
        self.assertIsNone(row['engine']['working_set_bytes'])

    def test_same_basename_in_another_directory_is_not_engine(self):
        self.backend.probes[20]['image'] = r'C:\other\Godot_v4.7-stable_win64.exe'
        self.assertEqual(self.sampler().sample()['engine']['status'], 'missing_child')

    def test_nested_engine_requires_verified_ancestor(self):
        self.backend.probes[20] = process(20, r'C:\pinned\helper.exe', 105)
        self.backend.parents[30] = 20
        self.backend.probes[30] = process(30)
        self.assertEqual(self.sampler().sample()['engine']['pid'], 30)

    def test_inaccessible_descendant_cannot_hide_second_engine(self):
        self.backend.parents[21] = 10
        self.backend.probes[21] = memory.absent('access_denied', winerror=5)
        row = self.sampler().sample()
        self.assertEqual(row['engine']['status'], 'descendant_access_denied')
        self.assertIsNone(row['engine']['working_set_bytes'])

    def test_pid_reuse_after_snapshot_is_rejected(self):
        self.backend.probes[20]['creation_filetime'] = 201
        self.assertEqual(self.sampler().sample()['engine']['status'], 'descendant_identity_race')

    def test_descendant_older_than_launched_root_is_rejected(self):
        self.backend.probes[20]['creation_filetime'] = 99
        self.assertEqual(self.sampler().sample()['engine']['status'], 'descendant_identity_race')

    def test_reused_ancestor_pid_is_rejected(self):
        self.backend.probes[20] = process(20, r'C:\pinned\helper.exe', 150)
        self.backend.parents[30] = 20
        self.backend.probes[30] = process(30, birth=140)
        self.assertEqual(self.sampler().sample()['engine']['status'], 'ancestor_identity_race')

    def test_changed_descendant_identity_between_polls(self):
        sampler = self.sampler()
        self.assertEqual(sampler.sample()['engine']['status'], 'ok')
        self.now = 1
        self.backend.probes[20]['creation_filetime'] = 115
        self.assertEqual(sampler.sample()['engine']['status'], 'descendant_identity_changed')

    def test_root_identity_is_bound_to_original_handle_observation(self):
        sampler = self.sampler()
        self.backend.root['creation_filetime'] = 90
        self.assertEqual(sampler.sample()['engine']['status'], 'root_identity_changed')

    def test_root_exit_does_not_emit_old_engine_measurement(self):
        sampler = self.sampler()
        self.backend.root = memory.absent('process_exited', pid=10)
        row = sampler.sample()
        self.assertEqual(row['engine']['status'], 'root_unavailable')
        self.assertIsNone(row['engine']['working_set_bytes'])
        self.assertEqual(self.backend.snapshots, 0)

    def test_polling_is_bounded(self):
        sampler = self.sampler()
        sampler.sample()
        row = sampler.sample()
        self.assertEqual(row['status'], 'throttled')
        self.assertIsNone(row['engine']['working_set_bytes'])
        self.assertEqual(self.backend.snapshots, 1)

    def test_descendant_limit_prevents_partial_unique_selection(self):
        for pid in range(100, 100 + memory.MAX_DESCENDANTS):
            self.backend.parents[pid] = 10
        self.assertEqual(self.sampler().sample()['engine']['status'], 'descendant_limit')
        self.assertEqual(self.backend.inspected, [])

    def test_depth_limit_prevents_ignoring_deeper_competitor(self):
        parent = 20
        for pid in range(30, 30 + memory.MAX_DEPTH):
            self.backend.parents[pid] = parent
            parent = pid
        self.assertEqual(self.sampler().sample()['engine']['status'], 'ancestry_depth_limit')

    def test_self_role_requires_exact_launched_image(self):
        self.assertEqual(self.sampler(role='self').sample()['engine']['status'], 'image_mismatch')
        self.backend.root['image'] = ENGINE
        self.assertEqual(self.sampler(role='self').sample()['engine']['pid'], 10)
        self.assertEqual(self.backend.snapshots, 0)

    def test_true_zero_remains_a_successful_numeric_measurement(self):
        self.backend.probes[20]['working_set_bytes'] = 0
        row = self.sampler().sample()['engine']
        self.assertEqual(row['status'], 'ok')
        self.assertEqual(row['working_set_bytes'], 0)

    def test_snapshot_failure_has_explicit_absence(self):
        self.backend.snapshot = lambda: memory.absent('access_denied', winerror=5)
        row = self.sampler().sample()['engine']
        self.assertEqual(row['status'], 'snapshot_access_denied')
        self.assertIsNone(row['working_set_bytes'])

    def test_invalid_configuration_is_rejected(self):
        for interval in (0, float('nan'), float('inf')):
            with self.assertRaises(ValueError):
                self.sampler(minimum_interval=interval)
        with self.assertRaises(ValueError):
            memory.WindowsMemorySampler(SimpleNamespace(pid=10, _handle=1010), 'Godot.exe', backend=self.backend)


class BackendLifetimeTests(unittest.TestCase):
    def test_owned_process_handle_closed_on_probe_exception(self):
        backend = memory.WindowsBackend.__new__(memory.WindowsBackend)
        opened, closed = [], []
        backend.kernel = SimpleNamespace(OpenProcess=lambda *args: opened.append(args) or 123,
                                         CloseHandle=lambda handle: closed.append(handle))
        def fail(*args):
            raise RuntimeError('probe failed')
        backend.inspect_handle = fail
        with self.assertRaises(RuntimeError):
            backend.inspect_pid(20)
        self.assertEqual(opened, [(0x101000, False, 20)])
        self.assertEqual(closed, [123])


class LinuxTests(unittest.TestCase):
    def test_vmrss_uses_bytes_and_missing_is_none(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / '42').mkdir()
            status = root / '42/status'
            status.write_text('Name:\tengine\nVmRSS:\t1234 kB\n')
            self.assertEqual(memory.linux_rss_bytes(42, root), 1234 * 1024)
            status.write_text('VmRSS:\t0 kB\n')
            self.assertEqual(memory.linux_rss_bytes(42, root), 0)
            status.write_text('Name:\tengine\n')
            self.assertIsNone(memory.linux_rss_bytes(42, root))
            self.assertIsNone(memory.linux_rss_bytes(43, root))

    @unittest.skipUnless(sys.platform.startswith('linux'), 'Linux /proc only')
    def test_live_linux_self_readback(self):
        self.assertGreater(memory.linux_rss_bytes(os.getpid()), 0)


class EngineBindingTests(unittest.TestCase):
    def test_console_sibling_is_explicit_and_checked_after_execution(self):
        with tempfile.TemporaryDirectory() as temporary:
            wrapper = Path(temporary) / 'Godot_v4.7-stable_win64_console.exe'
            engine = Path(temporary) / 'Godot_v4.7-stable_win64.exe'
            wrapper.write_bytes(b'wrapper bytes')
            self.assertEqual(memory.resolve_windows_engine(wrapper)['status'], 'engine_executable_unavailable')
            engine.write_bytes(b'pinned engine bytes')
            binding = memory.resolve_windows_engine(wrapper)
            self.assertEqual(binding['role'], 'descendant')
            self.assertEqual(Path(binding['expected_image']), engine.resolve())
            self.assertEqual(memory.verify_engine_bytes(binding)['status'], 'ok')
            engine.write_bytes(b'changed engine bytes')
            self.assertEqual(memory.verify_engine_bytes(binding)['status'], 'engine_executable_changed')

    def test_direct_engine_and_unknown_names_are_distinct(self):
        with tempfile.TemporaryDirectory() as temporary:
            engine = Path(temporary) / 'Godot_v4.7-stable_win64.exe'
            engine.write_bytes(b'engine')
            self.assertEqual(memory.resolve_windows_engine(engine)['role'], 'self')
            self.assertEqual(memory.resolve_windows_engine(Path(temporary) / 'python.exe')['status'], 'unknown_engine_path')


class RunnerMemoryIntegrationTests(unittest.TestCase):
    def invoke(self, directory, *, unknown=False, change_bytes=False):
        import run_rapier_adversarial as runner
        wrapper = directory / ('unknown.exe' if unknown else 'Godot_v4.7-stable_win64_console.exe')
        engine = directory / 'Godot_v4.7-stable_win64.exe'
        wrapper.write_bytes(b'wrapper')
        engine.write_bytes(b'engine')
        launched = SimpleNamespace(pid=10, _handle=1010)
        launched.poll = mock.Mock(side_effect=[None, None, 0])
        def wait(timeout):
            if change_bytes:
                engine.write_bytes(b'changed')
            return 0
        launched.wait = wait
        observation = {'schema': memory.SCHEMA, 'status': 'sampled', 'scope': 'descendant',
                       'root': process(10, WRAPPER, 100, 2_000_000), 'engine': process(20)}
        sampler = SimpleNamespace(sample=lambda: copy.deepcopy(observation))
        with mock.patch.object(runner.sys, 'platform', 'win32'), \
             mock.patch.object(runner.subprocess, 'Popen', return_value=launched), \
             mock.patch.object(runner, 'rss_bytes', return_value=2_000_000), \
             mock.patch.object(runner.time, 'sleep'), \
             mock.patch.object(memory, 'WindowsMemorySampler', return_value=sampler):
            result = runner.invoke([str(wrapper)], directory, directory / 'case', 5)
        rows = json.loads((directory / 'case/process-memory.json').read_text())
        return result, rows

    def test_launcher_peak_stays_separate_from_verified_engine(self):
        with tempfile.TemporaryDirectory() as temporary:
            result, rows = self.invoke(Path(temporary))
            self.assertEqual(result['rss_scope'], 'launcher_only')
            self.assertEqual(result['rss_peak_bytes'], 2_000_000)
            self.assertEqual(result['verified_engine_peak_bytes'], 50_000_000)
            self.assertEqual(result['verified_engine_sample_count'], 2)
            self.assertEqual(len(rows), 2)
            self.assertTrue(result['engine_executable_binding']['stable'])
            self.assertEqual(result['engine_resident_metric'], 'working_set_bytes')

    def test_unknown_engine_keeps_missing_rows_without_root_fallback(self):
        with tempfile.TemporaryDirectory() as temporary:
            result, rows = self.invoke(Path(temporary), unknown=True)
            self.assertFalse(result['engine_rss_available'])
            self.assertIsNone(result['verified_engine_peak_bytes'])
            self.assertEqual(result['verified_engine_sample_count'], 0)
            self.assertEqual(result['engine_memory_status_counts'], {'unknown_engine_path': 2})
            self.assertTrue(all(row['engine']['working_set_bytes'] is None for row in rows))

    def test_changed_engine_bytes_invalidate_verified_peak_but_preserve_rows(self):
        with tempfile.TemporaryDirectory() as temporary:
            result, rows = self.invoke(Path(temporary), change_bytes=True)
            self.assertFalse(result['engine_executable_binding']['stable'])
            self.assertFalse(result['engine_rss_available'])
            self.assertIsNone(result['verified_engine_peak_bytes'])
            self.assertEqual(result['verified_engine_sample_count'], 0)
            self.assertEqual(result['engine_memory_status_counts'], {'ok': 2})
            self.assertTrue(all(row['engine']['status'] == 'ok' for row in rows))


if __name__ == '__main__':
    unittest.main()
