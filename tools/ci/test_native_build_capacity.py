#!/usr/bin/env python3
"""Capacity controls preserve the original build path outside measured bounds."""
import copy
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock

import native_build_capacity as capacity


def host():
    return {'platform': 'linux', 'runner_environment': 'github-hosted', 'github_actions': True,
            'logical_cpus': 4, 'affinity_cpus': 4, 'available_memory_bytes': 16 * 1024 ** 3,
            'cgroup': {'complete': True, 'observed_hierarchy_nodes': 1,
                       'cpu_quota_capacity': None, 'memory_headroom_bytes': None}}


class CapacityTests(unittest.TestCase):
    def test_only_reviewed_configurations(self):
        self.assertEqual(capacity.select_jobs(host(), 4)[0], 4)
        self.assertEqual(capacity.select_jobs(host(), 2)[0], 2)
        for maximum in (0, 1, 3, 8, True, '4', None):
            with self.subTest(maximum=maximum), self.assertRaises(ValueError):
                capacity.select_jobs(host(), maximum)

    def test_unknown_or_other_hosts_retain_two(self):
        for key, value in (('platform', 'win32'), ('runner_environment', 'self-hosted'),
                           ('github_actions', False), ('logical_cpus', None),
                           ('affinity_cpus', None), ('available_memory_bytes', None),
                           ('logical_cpus', True), ('affinity_cpus', 0), ('cgroup', {})):
            with self.subTest(key=key, value=value):
                observed = host(); observed[key] = value
                self.assertEqual(capacity.select_jobs(observed, 4)[0], 2)

    def test_affinity_quota_and_memory_each_bound_parallelism(self):
        for key, value in (('logical_cpus', 2), ('affinity_cpus', 2),
                           ('available_memory_bytes', capacity.FOUR_WORKER_MEMORY_BYTES - 1)):
            observed = host(); observed[key] = value
            self.assertEqual(capacity.select_jobs(observed, 4)[0], 2)
        for key, value in (('cpu_quota_capacity', 3.99),
                           ('memory_headroom_bytes', capacity.FOUR_WORKER_MEMORY_BYTES - 1)):
            observed = host(); observed['cgroup'][key] = value
            self.assertEqual(capacity.select_jobs(observed, 4)[0], 2)
        observed = host()
        observed['available_memory_bytes'] = capacity.FOUR_WORKER_MEMORY_BYTES
        observed['cgroup'].update(cpu_quota_capacity=4, memory_headroom_bytes=capacity.FOUR_WORKER_MEMORY_BYTES)
        self.assertEqual(capacity.select_jobs(observed, 4)[0], 4)

    def test_malformed_or_nonfinite_resource_values_cannot_raise_cap(self):
        for value in (float('nan'), float('inf'), -1, 0, '4', True):
            observed = host(); observed['cgroup']['cpu_quota_capacity'] = value
            self.assertEqual(capacity.select_jobs(observed, 4)[0], 2)
        for value in (float('inf'), -1, '4294967296', True):
            observed = host(); observed['cgroup']['memory_headroom_bytes'] = value
            self.assertEqual(capacity.select_jobs(observed, 4)[0], 2)

    def make_hierarchy(self, directory):
        root = Path(directory) / 'cgroup'
        leaf = root / 'owner' / 'job'
        leaf.mkdir(parents=True)
        (root / 'cgroup.controllers').write_text('cpu memory pids\n')
        (root / 'owner' / 'cpu.max').write_text('200000 100000\n')
        (root / 'owner' / 'memory.max').write_text(str(8 * 1024 ** 3))
        (root / 'owner' / 'memory.current').write_text(str(5 * 1024 ** 3))
        (leaf / 'cpu.max').write_text('max 100000\n')
        (leaf / 'memory.max').write_text('max\n')
        membership = Path(directory) / 'membership'
        membership.write_text('0::/owner/job\n')
        return root, leaf, membership

    def test_parent_cgroup_limits_are_not_lost_under_unlimited_leaf(self):
        with tempfile.TemporaryDirectory() as directory:
            root, _, membership = self.make_hierarchy(directory)
            observed = capacity.cgroup_capacity(root, membership)
            self.assertEqual(observed['cpu_quota_capacity'], 2)
            self.assertEqual(observed['memory_headroom_bytes'], 3 * 1024 ** 3)
            self.assertEqual(observed['observed_hierarchy_nodes'], 3)
            machine = host(); machine['cgroup'] = observed
            self.assertEqual(capacity.select_jobs(machine, 4)[0], 2)

    def test_cgroup_paths_unknown_controllers_and_bad_quotas_refuse(self):
        with tempfile.TemporaryDirectory() as directory:
            root, leaf, membership = self.make_hierarchy(directory)
            for text in ('0::/../outside\n', '2:cpu:/owner/job\n', '0::/absent\n'):
                membership.write_text(text)
                with self.assertRaises(ValueError):
                    capacity.cgroup_capacity(root, membership)
            membership.write_text('0::/owner/job\n')
            for text in ('max 0', 'nan 100000', '400000', '0 100000'):
                (leaf / 'cpu.max').write_text(text)
                with self.assertRaises(ValueError):
                    capacity.cgroup_capacity(root, membership)
            (leaf / 'cpu.max').write_text('max 100000')
            (root / 'cgroup.controllers').write_text('pids')
            with self.assertRaises(ValueError):
                capacity.cgroup_capacity(root, membership)

    def test_failed_probe_falls_back_without_host_path_disclosure(self):
        with mock.patch.object(capacity.os, 'sched_getaffinity', side_effect=OSError('private host path')):
            observed = capacity.observe_host()
        self.assertFalse(observed['cgroup']['complete'])
        self.assertNotIn('private host path', json.dumps(observed))
        self.assertEqual(capacity.select_jobs(observed, 4)[0], 2)

    def test_cli_binds_source_and_emits_only_bounded_output(self):
        source = {'commit': 'a' * 40, 'tree': 'b' * 40, 'run_id': '10', 'run_attempt': '1',
                  'job': 'linux-build', 'tracked_delta_sha256': None}
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory); report = root / 'capacity.json'; output = root / 'output'
            argv = ['capacity', '--target', 'linux', '--maximum', '4', '--expected-source', source['commit'], '--output', str(report)]
            with mock.patch('sys.argv', argv), mock.patch.dict(capacity.os.environ, {'GITHUB_SHA': source['commit'], 'GITHUB_OUTPUT': str(output)}), \
                    mock.patch.object(capacity.execution_telemetry, 'source_identity', return_value=source), \
                    mock.patch.object(capacity, 'observe_host', return_value=host()), mock.patch('builtins.print'), \
                    mock.patch.object(capacity.subprocess, 'run', return_value=capacity.subprocess.CompletedProcess([], 0)):
                self.assertEqual(capacity.main(), 0)
            self.assertEqual(output.read_text(), 'scons_jobs=4\n')
            record = json.loads(report.read_text())
            self.assertEqual(record['source'], source)
            self.assertEqual(record['qualification'], 'not-established-by-resource-observation')
            for key, value in (('commit', 'c' * 40), ('tree', ''), ('run_id', None), ('run_attempt', '0'),
                               ('job', None), ('tracked_delta_sha256', 'd' * 64)):
                changed = copy.deepcopy(source); changed[key] = value
                with mock.patch('sys.argv', argv), mock.patch.dict(capacity.os.environ, {'GITHUB_SHA': source['commit'], 'GITHUB_OUTPUT': str(output)}), \
                        mock.patch.object(capacity.execution_telemetry, 'source_identity', return_value=changed), self.assertRaises(ValueError):
                    capacity.main()
                self.assertEqual(output.read_text(), 'scons_jobs=4\n')

    def test_complete_label_cannot_replace_actual_cgroup_observations(self):
        for key in ('cpu_quota_capacity', 'memory_headroom_bytes', 'observed_hierarchy_nodes'):
            observed = host(); observed['cgroup'].pop(key)
            self.assertEqual(capacity.select_jobs(observed, 4)[0], 2)
        for value in (0, None, True):
            observed = host(); observed['cgroup']['observed_hierarchy_nodes'] = value
            self.assertEqual(capacity.select_jobs(observed, 4)[0], 2)

    def test_real_dirty_checkout_cannot_publish_capacity_even_with_clean_identity_label(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            def git(*args):
                return capacity.subprocess.check_output(['git', '-C', str(root), *args], stderr=capacity.subprocess.DEVNULL).decode().strip()
            git('init', '-q')
            (root / 'source.txt').write_text('original\n')
            git('add', 'source.txt')
            git('-c', 'user.name=Capacity fixture', '-c', 'user.email=fixture@example.invalid', 'commit', '-qm', 'fixture')
            source = {'commit': git('rev-parse', 'HEAD'), 'tree': git('rev-parse', 'HEAD^{tree}'),
                      'run_id': '10', 'run_attempt': '1', 'job': 'linux-build', 'tracked_delta_sha256': None}
            (root / 'source.txt').write_text('changed\n')
            output, report = root / 'output', root / 'receipt.json'
            argv = ['capacity', '--target', 'linux', '--maximum', '4', '--expected-source', source['commit'], '--output', str(report)]
            with mock.patch('sys.argv', argv), mock.patch.object(capacity, 'ROOT', root), \
                    mock.patch.dict(capacity.os.environ, {'GITHUB_SHA': source['commit'], 'GITHUB_OUTPUT': str(output)}), \
                    mock.patch.object(capacity.execution_telemetry, 'source_identity', return_value=source), \
                    self.assertRaisesRegex(ValueError, 'Tracked checkout'):
                capacity.main()
            self.assertFalse(output.exists())
            self.assertFalse(report.exists())


if __name__ == '__main__':
    unittest.main()
