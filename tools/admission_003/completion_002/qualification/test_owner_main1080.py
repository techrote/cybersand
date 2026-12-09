#!/usr/bin/env python3
"""Adverse raw-frame validation controls; synthetic frames have no FPS credit."""
import copy
import unittest

import run_owner_main1080 as capture


class FrameControls(unittest.TestCase):
    def setUp(self):
        self.identity = dict(source="a" * 40, probe_hash="b" * 64, parent_hash="c" * 64,
                             start_hash="d" * 64, producer_hash="e" * 64)
        self.data = {"schema": "cybersand.admission003.owner-main1080.v1", "passed": True, "failures": [],
            "source_revision": self.identity["source"], "probe_sha256": self.identity["probe_hash"],
            "parent_probe_sha256": self.identity["parent_hash"], "authored_start_sha256": self.identity["start_hash"],
            "producer_manifest_sha256": self.identity["producer_hash"], "display": "Windows", "driver": "opengl3_angle",
            "window_size": [1920, 1080], "rectangle_cap": 32768, "native_active_core_capacity": 1024,
            "physics_ticks_per_second": 60, "max_fps": 0, "single_production_source": False, "timing_enabled": True,
            "requested_samples_per_window": 600, "order": [True, False, False, True], "observer_drops": 0,
            "authored_start_origin": "provided_frozen_fixture", "adapter": "synthetic validator fixture", "vsync_mode": 1,
            "capture": {"saved": True, "width": 1920, "height": 1080}, "windows": []}
        for block, cache in enumerate(self.data["order"]):
            for phase in ("paused", "active"):
                first = {"time_usec": 100, "drawn_frames": 1, "native_tick": 0, "actor_tick": 0}
                samples = []
                for index in range(1, 601):
                    samples.append({"time_usec": 100 + index * 20000, "drawn_frames": 1 + index,
                        "interval_usec": 20000, "drawn_delta": 1, "cache": {"active": cache},
                        "paused": phase == "paused", "actor_fault": "", "frame_error": "", "observer_call_usec": 10,
                        "native_tick": index if phase == "active" else 0, "actor_tick": index if phase == "active" else 0})
                self.data["windows"].append({"block": block, "phase": phase, "cache_requested": cache,
                    "completed": True, "command_refusals": 0, "requested_samples": 600, "first": first, "samples": samples})

    def valid(self):
        return capture.validate(self.data, **self.identity)

    def test_raw_intervals_reproduce_rate_and_tails_without_claiming_sixty(self):
        result = self.valid()
        self.assertEqual(len(result), 4)
        for summary in result.values():
            self.assertEqual(summary["samples"], 1200)
            self.assertEqual(summary["effective_fps"], 50)
            self.assertEqual(summary["p99_usec"], 20000)
            self.assertEqual(summary["intervals_over_60hz"], 1200)
            self.assertFalse(summary["effective_rate_at_least_60"])

    def test_smaller_raster_refused(self):
        self.data["window_size"] = [1280, 900]
        with self.assertRaisesRegex(ValueError, "1080p"):
            self.valid()

    def test_missing_raw_sample_refused(self):
        self.data["windows"][0]["samples"].pop()
        with self.assertRaisesRegex(ValueError, "raw"):
            self.valid()

    def test_missed_or_synthetic_draw_refused(self):
        self.data["windows"][0]["samples"][0]["drawn_delta"] = 2
        with self.assertRaisesRegex(ValueError, "naturally returned"):
            self.valid()

    def test_ineffective_cache_switch_refused(self):
        self.data["windows"][2]["samples"][0]["cache"]["active"] = True
        with self.assertRaisesRegex(ValueError, "Cache switch"):
            self.valid()

    def test_paused_owner_motion_refused(self):
        self.data["windows"][0]["samples"][300]["native_tick"] = 1
        with self.assertRaisesRegex(ValueError, "Paused owner"):
            self.valid()

    def test_active_owner_stall_refused(self):
        self.data["windows"][1]["samples"][-1]["actor_tick"] = 0
        with self.assertRaisesRegex(ValueError, "Active owner"):
            self.valid()

    def test_observer_drop_refused(self):
        self.data["observer_drops"] = 1
        with self.assertRaisesRegex(ValueError, "dropped"):
            self.valid()

    def test_workload_substitution_refused(self):
        self.data["authored_start_sha256"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "workload"):
            self.valid()

    def test_capacity_change_refused(self):
        self.data["rectangle_cap"] = 65536
        with self.assertRaisesRegex(ValueError, "capacity"):
            self.valid()


if __name__ == "__main__":
    unittest.main()
