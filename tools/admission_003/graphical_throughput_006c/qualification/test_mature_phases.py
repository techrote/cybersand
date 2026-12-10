"""Adverse controls for attribution, censored evidence and unequal work."""
import copy
import json
import unittest

import read_mature_phases as reader


def terminal():
    samples = [{"phase": "growth", "tick": 0, "world_generation": 3, "native_ms": 100,
                "acknowledgement_ms": 0, "visited_cells": 50, "scheduled_jobs": 1, "eligible_cores": 1, "moves": 2}]
    tick = 32768
    for phase, count in (("mature-before-cut", 257), ("damage-response", 32), ("mature-after-cut", 257)):
        for _ in range(count):
            tick += 1
            samples.append({"phase": phase, "tick": tick, "world_generation": 3, "native_ms": .04,
                            "acknowledgement_ms": 200, "visited_cells": 0, "scheduled_jobs": 0,
                            "eligible_cores": 0, "moves": 0})
    performance = {"response_steps": 32, "cut_acknowledgement_ms": 300, "live_edit_acknowledgement_ms": 400,
                   "natural_shutdown": True, "persistence_scope": "authored seed start", "cut_cells": 20,
                   "live_edit_cells": 13, "cut_tick": 33025, "live_edit_tick": tick + 64, "recipe": {"fixed": True}}
    performance.update({k: {} for k in ("seed_census", "mature_census", "recovered_census", "live_edit_census",
        "reopened_census", "cut_before_materials", "cut_erased_materials", "cut_recovered_materials")})
    return {"schema": "cybersand.megaflora-performance.app.v1", "ok": True, "checks": 1000,
            "failures": [], "native_backend": True,
            "source_identity": {"performance_app_sha256": reader.FIXTURE, "performance_fixture_sha256": reader.RECIPE},
            "performance": performance, "progress_observations": [], "samples": samples,
            "play_windows": [{"phase": "growth", "first_tick": 0, "last_tick": 32768, "completed_ticks": 32768,
                              "requested_ticks": 32768, "elapsed_seconds": 600, "frames": 4000,
                              "frame_ms_p50": 150, "frame_ms_p95": 190, "frame_ms_max": 250}],
            "frames": [{"name": name, "sha256": "0" * 64, "width": 1600, "height": 900,
                        "publication_witness": {"native_tick": tick}} for name in reader.CAPTURES],
            "authored_transitions": []}


def raw(value):
    return ("2026-12-10T12:00:00.000Z " + reader.TERMINAL + json.dumps(value) + "\n").encode()


class MaturePhaseTests(unittest.TestCase):
    def test_rest_ack_is_not_mislabeled_gpu_or_pacing_time(self):
        report = reader.reduce_log(raw(terminal()))
        rest = report["phases"]["pre_cut_rest"]
        self.assertEqual(rest["wall_seconds"], 51.4)
        self.assertAlmostEqual(rest["native_reported_ms"], 10.28)
        self.assertAlmostEqual(rest["acknowledgement_minus_reported_native_ms"], 51389.72)
        self.assertTrue(all(value is None for value in rest["components_seconds"].values()))
        self.assertFalse(report["gpu_execution_timing_available"])
        self.assertFalse(report["original_acceptance_claim"])
        self.assertIsNone(report["phases"]["growth"]["native_reported_ms"])
        self.assertIsNone(report["phases"]["growth"]["frame_distribution"]["p99_ms"])
        self.assertIsNone(report["phases"]["application_startup"]["wall_seconds"])

    def test_censored_progress_never_becomes_natural_pass(self):
        row = {"phase": "damage-response", "elapsed_msec": 1200010, "phase_elapsed_msec": 190000,
               "tick": 33600, "publication_serial": 9999, "world_generation": 3,
               "process_frames": 5000, "rendered_frames": 5000}
        report = reader.reduce_log((reader.PROGRESS + json.dumps(row) + "\n").encode())
        self.assertEqual(report["status"], "censored_or_incomplete_no_terminal")
        self.assertIsNone(report["work"])
        self.assertFalse(report["original_acceptance_claim"])
        self.assertIsNone(report["phases"]["damage_response"]["wall_seconds"])
        repeated = reader.reduce_log(((reader.PROGRESS + json.dumps(row) + "\n") * 3).encode())
        self.assertEqual(repeated["unique_progress_rows"], 1)
        self.assertEqual(repeated["exact_duplicate_progress_rows"], 2)
        self.assertEqual(repeated["status"], "censored_or_incomplete_no_terminal")

    def test_duplicate_and_nonfinite_evidence_rejected(self):
        for data in (raw(terminal()) * 2, b'MEGAFLORA_PERFORMANCE_APP_RESULT {"x":1,"x":2}\n',
                     b'MEGAFLORA_PERFORMANCE_APP_RESULT {"x":NaN}\n'):
            with self.subTest(data=data[:50]), self.assertRaises(ValueError):
                reader.reduce_log(data)

    def test_genuine_failed_terminal_keeps_partial_work_without_future_phase_invention(self):
        value=terminal();value["ok"]=False;value["failures"]=["gallery frame begins at a paused native boundary: performance-settled"]
        value["samples"]=[r for r in value["samples"] if r["phase"] in ("growth","mature-before-cut")]
        value["frames"]=[];value["performance"].pop("response_steps")
        result=reader.reduce_log(raw(value))
        self.assertEqual(result["status"],"failed_terminal_observed")
        self.assertFalse(result["producer_ok"])
        self.assertEqual(result["work"]["manual"]["mature-before-cut"]["steps"],257)
        self.assertNotIn("damage-response",result["work"]["manual"])
        self.assertIsNone(result["phases"]["damage_response"]["wall_seconds"])
        self.assertEqual(result["phases"]["gallery_capture"]["captures"],[])
        self.assertFalse(result["original_acceptance_claim"])

    def test_removed_step_changed_fixture_and_tick_jump_rejected(self):
        for change in ("step", "fixture", "jump", "capture"):
            value = terminal()
            if change == "step": value["samples"].pop(3)
            if change == "fixture": value["source_identity"]["performance_app_sha256"] = "0" * 64
            if change == "jump": value["samples"][5]["tick"] += 1
            if change == "capture": value["frames"].pop()
            with self.subTest(change=change), self.assertRaises(ValueError):
                reader.reduce_log(raw(value))

    def test_different_work_or_hosts_prevents_causal_speedup_claim(self):
        a = reader.reduce_log(raw(terminal()), {"same_host_session_id": "first"})
        b = copy.deepcopy(a)
        b["provenance"]["same_host_session_id"] = "second"
        b["work"]["manual"]["damage-response"]["steps"] -= 1
        result = reader.compare(a, b)
        self.assertFalse(result["equal_work_application_claim_allowed"])
        self.assertEqual(len(result["reasons"]), 3)
        result = reader.compare(a, a)
        self.assertFalse(result["equal_work_application_claim_allowed"])
        self.assertEqual(len(result["reasons"]), 1)  # Whole physical identity is still absent.


if __name__ == "__main__":
    unittest.main()
