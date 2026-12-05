"""Corrupted-value controls, never synthetic actual-engine evidence."""
import copy
import json
import tempfile
import unittest
from pathlib import Path

from review_hosted_performance import check_run, read_raw


def flat(value, count):
    return {"count": count, "p50": value, "p95": value, "p99": value, "max": value}


def fixture(profile="single_cut"):
    """Uniform values make every expected quantile explicit and independent."""
    loaded = profile == "single_cut"
    native = 9 if loaded else 0
    material = [0] * 256
    material[1], material[43] = 2048, 18 if loaded else 0
    samples = []
    for interval in range(192):
        active = native if interval < 191 else 0
        samples.append({
            "interval": interval, "tick": interval + 2,
            "motion_active_before": native, "motion_active": active,
            "deposited": native - active, "wave_workers_observed": 1,
            "owner_interval_usec": 100, "status_observation_usec": 4,
            "native_tick_usec": 5, "motion_ns": 600, "publication_ns": 200,
            "last_mechanical_segment_usec": 7, "engine_static_memory_bytes": 256,
        })
    stages = ["prepare", "frozen", "geometry", "reserve_placement", "commit_placement", "terrain"]
    raw = {
        "ok": True, "failures": [], "checks": 1009 if loaded else 602,
        "profile": profile, "workers_requested": 1, "mechanical_segments": 4,
        "canonical_405_matched_cases": "NOT_RUN", "physical_owner_acceptance": False,
        "samples": samples, "initial_motion_active": native,
        "peak_motion_active": native, "final_motion_active": 0, "final_deposited": native,
        "traces": [{"tick": tick, "material_counts": list(material),
                    "sample_sha256": "0" * 64, "native_hash": "0" * 16}
                   for tick in range(1, 194, 16)],
        "admissions": [{"accepted": True, "representation": "native", "whole_admission_usec": 150,
                        "stages": [{"operation": stage, "accepted": True, "duration_usec": 5}
                                   for stage in stages]}] if loaded else [],
        "cut_api_usec": [8] if loaded else [], "preparation_usec": 20, "shutdown_usec": 30,
    }
    empty = flat(None, 0)
    reduced = {
        "traces": copy.deepcopy(raw["traces"]), "checks": raw["checks"],
        "intervals": 192, "workers_configured": 1,
        "final_motion_active": 0, "final_deposited": native,
        "owner_usec": flat(100, 192), "loaded_owner_usec": flat(100, 192) if loaded else empty,
        "status_usec": flat(4, 192), "native_tick_usec": flat(5, 192),
        "native_motion_usec": flat(.6, 192), "native_publication_usec": flat(.2, 192),
        "last_mechanical_segment_usec": flat(7, 192),
        "admission_usec": flat(150, 1) if loaded else empty,
        "cut_api_usec": flat(8, 1) if loaded else empty,
        "wave_workers_observed": [1], "engine_static_memory_max_bytes": 256,
        "process_memory": {"measured": True, "child_returncode": 0, "peak_rss_bytes": 1024},
        "bridge_call_usec_by_operation": {stage: flat(5, 1) for stage in stages} if loaded else {},
        "owner_work_outside_measured_bridge_calls_usec": flat(120, 1) if loaded else empty,
        "longest_measured_bridge_call_usec": 5 if loaded else 0,
        "preparation_usec": 20, "shutdown_usec": 30,
    }
    return raw, reduced


class HostedPerformanceReviewTests(unittest.TestCase):
    def test_uniform_values_and_empty_admission_population(self):
        for profile in ("single_cut", "empty"):
            with self.subTest(profile=profile):
                raw, reduced = fixture(profile)
                result = check_run(raw, reduced, profile, 1)
                self.assertEqual(result["longest_measured_bridge_usec"], 5 if profile == "single_cut" else 0)

    def test_every_published_decomposition_and_duration_is_bound(self):
        mutations = [
            lambda r: r["bridge_call_usec_by_operation"]["prepare"].update(p50=4),
            lambda r: r["bridge_call_usec_by_operation"]["prepare"].update(count=2),
            lambda r: r["bridge_call_usec_by_operation"].pop("prepare"),
            lambda r: r["bridge_call_usec_by_operation"].update(extra=flat(1, 1)),
            lambda r: r["owner_work_outside_measured_bridge_calls_usec"].update(p99=119),
            lambda r: r["owner_work_outside_measured_bridge_calls_usec"].update(count=2),
            lambda r: r.update(longest_measured_bridge_call_usec=4),
            lambda r: r.update(preparation_usec=19),
            lambda r: r.update(shutdown_usec=29),
        ]
        for index, mutate in enumerate(mutations):
            with self.subTest(mutation=index):
                raw, reduced = fixture()
                mutate(reduced)
                with self.assertRaises(ValueError):
                    check_run(raw, reduced, "single_cut", 1)

    def test_omitted_published_observations_cannot_become_pass(self):
        for field in ("bridge_call_usec_by_operation", "owner_work_outside_measured_bridge_calls_usec",
                      "longest_measured_bridge_call_usec", "preparation_usec", "shutdown_usec"):
            with self.subTest(field=field):
                raw, reduced = fixture()
                del reduced[field]
                with self.assertRaises(ValueError):
                    check_run(raw, reduced, "single_cut", 1)

    def test_duration_values_must_be_finite_nonnegative_numbers(self):
        for field in ("preparation_usec", "shutdown_usec"):
            for value in (-1, float("nan"), float("inf"), True, "20"):
                with self.subTest(field=field, value=value):
                    raw, reduced = fixture()
                    raw[field] = reduced[field] = value
                    with self.assertRaises(ValueError):
                        check_run(raw, reduced, "single_cut", 1)

    def test_nested_time_and_raw_bridge_changes_are_not_hidden(self):
        raw, reduced = fixture()
        raw["admissions"][0]["stages"][0]["duration_usec"] = 6
        with self.assertRaises(ValueError):
            check_run(raw, reduced, "single_cut", 1)
        raw, reduced = fixture()
        for stage in raw["admissions"][0]["stages"]:
            stage["duration_usec"] = 30
        with self.assertRaises(ValueError):
            check_run(raw, reduced, "single_cut", 1)

    def test_successful_terminal_never_hides_engine_diagnostics(self):
        raw, reduced = fixture()
        terminal = ("M5_RENAISSANCE_BENCHMARK " + json.dumps(raw) + "\n" +
                    "M5_BENCHMARK_PROCESS_MEMORY " + json.dumps(reduced["process_memory"]) + "\n")
        with tempfile.TemporaryDirectory() as directory:
            log = Path(directory) / "raw.log"
            log.write_text(terminal)
            self.assertEqual(read_raw(log), (raw, reduced["process_memory"]))
            for diagnostic in ("SCRIPT ERROR:", "ERROR:", "FATAL:"):
                with self.subTest(diagnostic=diagnostic):
                    log.write_text(diagnostic + " injected diagnostic\n" + terminal)
                    with self.assertRaises(ValueError):
                        read_raw(log)


if __name__ == "__main__":
    unittest.main()
