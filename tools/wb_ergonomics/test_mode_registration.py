"""Reject mode substitution and retrospective observer/paired budget relaxation."""
from __future__ import annotations

import copy
import unittest

import benchmark


def registered(mode):
    return {"presentation_mode": mode, "budgets": {
        "observer_cpu_mean_ms_per_frame": {"micro": .10, "compact": .25, "expanded": .50, "laboratory": .75}[mode],
        "paired_median_frame_time_overhead_percent": 5.0,
        "paired_median_native_throughput_loss_percent": 5.0}}


class ModeCustody(unittest.TestCase):
    def test_each_new_mode_binds_its_prospective_budget(self):
        for mode in ("micro", "compact", "expanded", "laboratory"):
            record = registered(mode)
            benchmark._verify_mode_registration(record)
            for field in record["budgets"]:
                changed = copy.deepcopy(record)
                changed["budgets"][field] *= 2
                with self.subTest(mode=mode, field=field), self.assertRaises(ValueError):
                    benchmark._verify_mode_registration(changed)
            changed = copy.deepcopy(record)
            changed["presentation_mode"] = "off"
            with self.assertRaises(ValueError):
                benchmark._verify_mode_registration(changed)

    def test_mode_substitution_cannot_reuse_another_budget(self):
        changed = registered("laboratory")
        changed["presentation_mode"] = "compact"
        with self.assertRaises(ValueError):
            benchmark._verify_mode_registration(changed)

    def test_mode_campaign_keeps_four_balanced_pairs_per_workload(self):
        for mode in ("micro", "compact", "expanded", "laboratory"):
            arms = benchmark.schedule(mode=mode)
            self.assertEqual(len(arms), 17)
            for workload in ("ordinary", "actors"):
                paired = [arm for arm in arms if arm["workload"] == workload and arm["pair"] is not None]
                self.assertEqual(len(paired), 8)
                self.assertEqual(sum(arm["overlay"] for arm in paired[::2]), 2)
                for pair in range(1, 5):
                    modes = {arm["presentation_mode"] for arm in paired if arm["pair"] == pair}
                    self.assertEqual(modes, {"off", mode})
            with self.assertRaises(ValueError):
                benchmark.schedule(mode="unknown")

    def test_breadth_survey_is_balanced_and_cannot_claim_another_mode(self):
        arms = benchmark.schedule(mode="compact", survey=True)
        self.assertEqual(len(arms), 12)
        for workload in ("paused_small", "large2048", "active_publication"):
            rows = [arm for arm in arms if arm["workload"] == workload]
            self.assertEqual(len(rows), 4)
            self.assertEqual(sum(arm["overlay"] for arm in rows[::2]), 1)
            for pair in (1, 2):
                self.assertEqual({arm["presentation_mode"] for arm in rows if arm["pair"] == pair}, {"off", "compact"})
        for options in ({"mode": "laboratory"}, {"smoke": True}, {"blueprint_pilot": True}):
            with self.subTest(options=options), self.assertRaises(ValueError):
                benchmark.schedule(survey=True, **options)

    def test_survey_replay_rejects_fabricated_paused_progression(self):
        base = {"schema": "wb-netgraph-matched-window-v2", "failures": [], "checks": 20,
            "engine": benchmark.common.VERSION, "workload": "paused_small", "overlay": True,
            "separated": False, "blueprint": False, "presentation_mode": "compact",
            "display": "fixture", "renderer": "fixture", "adapter": "fixture",
            "elapsed_seconds": 12.0, "frame_intervals_ms": [20.0] * 600,
            "settings": {"requested_measurement_seconds": 12.0, "frame_cap": 60,
                "native_workers_requested": 2, "warmup_seconds": 60.0,
                "native_pixel_target_hz": 60, "measurement_paused": True},
            "world_generation_start": 1, "world_generation_end": 1,
            "native_tick_start": 0, "native_tick_end": 1,
            "material_serial_start": 1, "material_serial_end": 1,
            "extent": [512, 512], "actors": 0, "bodies": 0}
        arm = {"workload": "paused_small", "overlay": True, "separated": False,
            "blueprint": False, "presentation_mode": "compact"}
        with self.assertRaisesRegex(ValueError, "active/paused progression"):
            benchmark._arm_metrics(base, {}, arm)
        base["native_tick_end"] = 0
        base["extent"] = [2048, 2048]
        with self.assertRaisesRegex(ValueError, "extent/pause"):
            benchmark._arm_metrics(base, {}, arm)
        base.update(workload="active_publication", extent=[512, 512], native_tick_end=2)
        base["settings"].update(measurement_paused=False, continuous_source=True)
        arm["workload"] = "active_publication"
        with self.assertRaisesRegex(ValueError, "continuing material publications"):
            benchmark._arm_metrics(base, {}, arm)

    def test_legacy_receipts_remain_explicitly_legacy(self):
        benchmark._verify_mode_registration({"budgets": {"observer_cpu_mean_ms_per_frame": .25}})
        self.assertTrue(all("presentation_mode" not in arm for arm in benchmark.schedule()))


if __name__ == "__main__":
    unittest.main()
