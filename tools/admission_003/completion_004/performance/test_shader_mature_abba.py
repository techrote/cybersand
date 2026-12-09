"""Adverse tests for additive comparison accounting, not application results."""
import copy
import json
from pathlib import Path
import unittest
import run_shader_mature_abba as reader


def terminal():
    row = {"acknowledgement_ms": 200.0, "native_ms": .02, "tick": 1,
           "eligible_cores": 0, "moves": 0, "scheduled_jobs": 0, "visited_cells": 0}
    samples = []
    for phase, count in (("growth", 1), ("mature-before-cut", 257), ("damage-response", 1), ("mature-after-cut", 257)):
        samples.extend(dict(row, phase=phase, tick=i + 1) for i in range(count))
    return {"samples": samples, "play_windows": [{"phase": "growth", "requested_ticks": 32768,
            "completed_ticks": 32768, "timeout_seconds": 1800}]}


def arms():
    phases = reader.phase_observations(terminal())
    result = []
    for i, label in enumerate(reader.ORDER):
        result.append({"arm": label, "returncode": 0, "result": {
            "status": "passed", "seconds": 1100 if label == "baseline" else 990,
            "margin_seconds": 100 if label == "baseline" else 210,
            "profile_roots": {key: 'C:/isolated/' + str(i) + '/' + key for key in reader.PROFILES},
            "video_adapter": "observed-test-adapter", "rendering_driver": "opengl3_angle", "root_hdr_2d": True,
            "engine": {"sha256": "test-engine"}, "runtime": {"sha256": "test-runtime"},
            "source_identity": {"performance_app_sha256": "test-fixture", "performance_fixture_sha256": "test-recipe"},
            "mature_census": {"test_counts": [1, 2]}, "recovered_census": {"test_counts": [2, 1]},
            "response_steps": 1, "phases": copy.deepcopy(phases)}})
    return result


class ReaderTests(unittest.TestCase):
    def test_complete_phase_statistics_and_trace(self):
        value = reader.phase_observations(terminal())
        self.assertEqual(value["mature-before-cut"]["acknowledgement_ms"]["count"], 257)
        self.assertEqual(value["mature-before-cut"]["acknowledgement_ms"]["sum"], 51400)
        self.assertEqual(len(value["damage-response"]["work_trace_sha256"]), 64)

    def test_fixed_population_cannot_shrink(self):
        t = terminal(); t["samples"].pop()
        with self.assertRaisesRegex(ValueError, "257"):
            reader.phase_observations(t)

    def test_rest_work_refuses(self):
        t = terminal(); t["samples"][1]["moves"] = 1
        with self.assertRaisesRegex(ValueError, "native work"):
            reader.phase_observations(t)

    def test_negative_counter_refuses(self):
        t = terminal(); t["samples"][0]["scheduled_jobs"] = -1
        with self.assertRaisesRegex(ValueError, "work counter"):
            reader.phase_observations(t)

    def test_missing_growth_work_refuses(self):
        t = terminal(); t["play_windows"][0]["completed_ticks"] = 32767
        with self.assertRaisesRegex(ValueError, "growth work"):
            reader.phase_observations(t)

    def test_changed_inner_watchdog_refuses(self):
        t = terminal(); t["play_windows"][0]["timeout_seconds"] = 1900
        with self.assertRaisesRegex(ValueError, "deadline"):
            reader.phase_observations(t)

    def test_nonfinite_timing_refuses(self):
        with self.assertRaises(ValueError): reader.distribution([1, float('nan')])
        with self.assertRaises(ValueError): reader.distribution([1, float('inf')])

    def test_balanced_original_observation_is_not_causal_claim(self):
        v = reader.compare(arms())
        self.assertEqual(v['candidate_over_baseline'], .9)
        self.assertTrue(v['observed_work_equal'])
        self.assertFalse(v['material_history_byte_equality_observed'])
        self.assertFalse(v['causal_gain_qualified'])

    def test_missing_arm_refuses(self):
        with self.assertRaisesRegex(ValueError, 'occurrence'): reader.compare(arms()[:3])

    def test_reordered_arm_refuses(self):
        v=arms();v[0],v[1]=v[1],v[0]
        with self.assertRaisesRegex(ValueError, 'occurrence'): reader.compare(v)

    def test_failed_original_refuses_comparison(self):
        for field in ('returncode','readback_error'):
            v=arms();v[1][field]=1
            with self.assertRaisesRegex(ValueError,'failed'):reader.compare(v)
        v=arms();v[1]['result']['status']='failed'
        with self.assertRaisesRegex(ValueError,'failed'):reader.compare(v)

    def test_profile_reuse_refuses(self):
        v=arms();v[2]['result']['profile_roots']=v[1]['result']['profile_roots']
        with self.assertRaisesRegex(ValueError,'reused'):reader.compare(v)

    def test_runtime_or_backend_substitution_refuses(self):
        for field in ('runtime','engine','video_adapter','rendering_driver','root_hdr_2d'):
            v=arms();v[1]['result'][field]='different'
            with self.assertRaisesRegex(ValueError,'identity'):reader.compare(v)

    def test_workload_substitution_refuses(self):
        v=arms();v[1]['result']['source_identity']['performance_app_sha256']='different'
        with self.assertRaisesRegex(ValueError,'workload'):reader.compare(v)

    def test_unequal_observed_work_stays_visible(self):
        for field,value in [('mature_census',{'different':1}),('recovered_census',{'different':1}),('response_steps',2)]:
            v=arms();v[1]['result'][field]=value
            self.assertFalse(reader.compare(v)['observed_work_equal'])
        v=arms();v[1]['result']['phases']['damage-response']['work_trace_sha256']='different'
        self.assertFalse(reader.compare(v)['observed_work_equal'])


if __name__=='__main__':unittest.main()
