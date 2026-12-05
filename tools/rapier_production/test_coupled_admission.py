#!/usr/bin/env python3
"""Negative controls for comparative claims, not physics oracle substitutes."""
import copy
from pathlib import Path
import subprocess
import tempfile
import unittest

import run_coupled_matrix as matrix


class ComparativeAdmission(unittest.TestCase):
    def setUp(self):
        self.configurations = matrix.CONFIGURATIONS[2:]
        self.profiles = [{"id":"witness", "workers":1}]
        self.rows = []
        for name in self.configurations:
            for attempt in range(8):
                self.rows.append({"configuration":name, "profile_key":"w1-witness", "attempt":attempt,
                                  "status":"pass", "trace_sha256":"same-physical-trace", "transaction_steps_per_second":100.0,
                                  "setup_us":10, "teardown_us":10,
                                  "timing_us":{"transaction_us":{"median":10, "p95":11, "p99":12, "max":13}}})

    def summary(self, rows):
        return matrix.summarize(rows, self.profiles, self.configurations, 8)["w1-witness"]

    def test_all_repeats_and_physical_traces_are_required(self):
        result = self.summary(self.rows)
        self.assertTrue(result["all_pass"] and result["all_traces_exact"])
        self.assertEqual(result["comparisons"]["backend_on_owned"]["paired_semantic_ratios"], [1.0] * 8)
        missing = self.summary(self.rows[:-1])
        self.assertFalse(missing["all_pass"])
        self.assertFalse(missing["comparisons"]["backend_on_owned"]["timing_comparable"])

    def test_same_count_duplicate_attempt_does_not_manufacture_coverage(self):
        rows = copy.deepcopy(self.rows)
        rows[-1]["attempt"] = 0
        result = self.summary(rows)
        self.assertFalse(result["all_pass"])
        self.assertNotIn("semantic_throughput_ratio", result["comparisons"]["backend_on_owned"])

    def test_changed_trajectory_refuses_a_fast_candidate(self):
        rows = copy.deepcopy(self.rows)
        rows[-1].update(trace_sha256="skipped-physical-step", transaction_steps_per_second=1000000.0)
        result = self.summary(rows)
        self.assertTrue(result["all_pass"])
        self.assertFalse(result["all_traces_exact"])
        self.assertNotIn("semantic_throughput_ratio", result["comparisons"]["backend_on_owned"])

    def test_failed_process_is_never_a_timing_sample(self):
        rows = copy.deepcopy(self.rows)
        rows[0]["status"] = "fail"
        result = self.summary(rows)
        self.assertFalse(result["all_pass"])
        self.assertNotIn("semantic_throughput_ratio", result["comparisons"]["backend_on_owned"])

    def test_interleaving_balances_first_and_second_execution(self):
        profiles = self.profiles + [{"id":"other", "workers":4}]
        schedule = list(matrix.schedule(profiles, self.configurations, 8, "interleaved"))
        self.assertEqual(len(schedule), 32)
        for profile in profiles:
            selected = [row for row in schedule if row[2] == profile]
            pairs = [selected[index:index + 2] for index in range(0, len(selected), 2)]
            self.assertEqual([pair[0][1] for pair in pairs].count(self.configurations[0]), 4)
            self.assertTrue(all(pair[0][3] == pair[1][3] for pair in pairs))
            self.assertTrue(all({row[1] for row in pair} == set(self.configurations) for pair in pairs))

    def test_native_change_cannot_invalidate_or_manufacture_unrelated_backend_pair(self):
        rows = copy.deepcopy(self.rows)
        cumulative = [dict(row, configuration=matrix.CUMULATIVE_CONFIGURATION,
                           trace_sha256="corrected native torque", transaction_steps_per_second=999999.0)
                      for row in self.rows if row["configuration"] == self.configurations[-1]]
        configurations = self.configurations + (matrix.CUMULATIVE_CONFIGURATION,)
        result = matrix.summarize(rows + cumulative, self.profiles, configurations, 8)["w1-witness"]
        self.assertTrue(result["all_pass"])
        self.assertFalse(result["all_traces_exact"])
        self.assertEqual(result["comparisons"]["backend_on_owned"]["paired_semantic_ratios"], [1.0] * 8)
        self.assertFalse(result["comparisons"]["native_on_owned_repaired"]["timing_comparable"])
        self.assertNotIn("semantic_throughput_ratio", result["comparisons"]["native_on_owned_repaired"])
        cumulative[-1]["status"] = "fail"
        result = matrix.summarize(rows + cumulative, self.profiles, configurations, 8)["w1-witness"]
        self.assertFalse(result["all_pass"])
        self.assertTrue(result["comparisons"]["backend_on_owned"]["timing_comparable"])
        self.assertFalse(result["comparisons"]["native_on_owned_repaired"]["physical_results_pass"])


class SourceAndRuntimeAdmission(unittest.TestCase):
    def test_actual_probe_and_reader_must_match_declared_source(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            for relative in matrix.APPARATUS_INPUTS:
                path = root / relative
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text('source-exact synthetic input\n')
            def git(*args):
                return subprocess.check_output(['git', '-C', str(root), *args], text=True).strip()
            git('init', '-q')
            git('config', 'core.autocrlf', 'false')
            git('config', 'user.email', 'qualification@example.invalid')
            git('config', 'user.name', 'Comparative admission fixture')
            git('add', '.')
            git('commit', '-qm', 'synthetic apparatus')
            self.assertEqual(matrix.apparatus_identity(root)['head'], git('rev-parse', 'HEAD'))
            for relative in ('tools/rapier_synthesis/run_workloads.py', 'tools/rapier_synthesis/workload_probe.gd'):
                path = root / relative
                original = path.read_bytes()
                path.write_bytes(original + b'uncommitted change\n')
                with self.assertRaisesRegex(ValueError, 'Uncommitted coupled apparatus'):
                    matrix.apparatus_identity(root)
                path.write_bytes(original)

    def test_published_candidate_never_becomes_the_historical_control(self):
        with tempfile.TemporaryDirectory() as temporary:
            base = Path(temporary)
            baseline, project = base / 'main', base / 'project'
            selected, candidates = {}, {}
            for kind in ('rapier', 'native'):
                relative = 'addons/' + kind + '/fixture.so'
                control = baseline / 'godot' / relative
                control.parent.mkdir(parents=True)
                control.write_bytes(('original-' + kind).encode() * 200)
                published = project / relative
                published.parent.mkdir(parents=True)
                published.write_bytes(('newly-published-' + kind).encode() * 200)
                candidate = base / (kind + '.so')
                candidate.write_bytes(('repaired-' + kind).encode() * 200)
                selected[relative] = {'sha256': matrix.admission.digest(control), 'size': control.stat().st_size}
                candidates[kind] = {'runtime_path': relative, 'library': str(candidate),
                    'runtime_sha256': matrix.admission.digest(candidate), 'runtime_size': candidate.stat().st_size}
            for repaired, native in ((False, None), (True, None), (True, candidates['native'])):
                overlays = matrix.stage_runtime_libraries(project, baseline, selected, repaired, candidates['rapier'], native)
                for kind in ('rapier', 'native'):
                    candidate = candidates[kind]
                    use_candidate = repaired if kind == 'rapier' else native is not None
                    expected = candidate['runtime_sha256'] if use_candidate else selected[candidate['runtime_path']]['sha256']
                    self.assertEqual(matrix.admission.digest(project / candidate['runtime_path']), expected)
                    self.assertEqual(overlays[candidate['runtime_path']]['sha256'], expected)
                    self.assertEqual(matrix.admission.digest(baseline / 'godot' / candidate['runtime_path']),
                                     selected[candidate['runtime_path']]['sha256'])


if __name__ == "__main__":
    unittest.main()
