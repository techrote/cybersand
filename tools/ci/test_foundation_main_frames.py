"""Adverse receipt controls for the supplemental Windows Main discriminator."""
import unittest

import probe_foundation_main_frames as probe


def receipt(smoke=True):
    order = [True, False] if smoke else [True, False, False, True]
    count = 3 if smoke else 144
    data = {"schema": "cybersand.foundation.main-draw-intervals.v1", "passed": True, "failures": [],
            "source_revision": "source", "probe_sha256": "probe", "authored_start_sha256": "start",
            "producer_manifest_sha256": "producer", "display": "Windows", "window_size": [1280, 900],
            "timing_enabled": True, "single_production_source": False, "native_active_core_capacity": 1024,
            "max_fps": 0, "physics_ticks_per_second": 60, "order": order, "windows": []}
    for block, cache in enumerate(order):
        for phase in ("paused", "active"):
            first = {"drawn_frames": 5, "time_usec": 1000, "native_tick": 10, "actor_tick": 10}
            samples = []
            for index in range(count):
                row = {**first, "drawn_frames": 6 + index, "drawn_delta": 1,
                       "time_usec": 1100 + index * 100, "interval_usec": 100,
                       "cache": {"active": cache}, "paused": phase == "paused", "actor_fault": "", "frame_error": ""}
                if phase == "active": row.update(native_tick=11 + index, actor_tick=11 + index)
                samples.append(row)
            data["windows"].append({"block": block, "phase": phase, "cache_requested": cache,
                "completed": True, "requested_samples": count, "command_refusals": 0, "first": first, "samples": samples})
    return data


def validate(data, smoke=True):
    return probe.validate_frames(data, smoke=smoke, source="source", probe_hash="probe",
                                 start_hash="start", producer_hash="producer")


class MainFramesControls(unittest.TestCase):
    def test_complete_natural_population(self):
        self.assertEqual(validate(receipt()), 12)
        self.assertEqual(validate(receipt(False), False), 1152)

    def test_incomplete_population_or_false_success(self):
        for mutation in (lambda d: d["windows"].pop(), lambda d: d["windows"][0]["samples"].pop(),
                         lambda d: d.update(passed=False), lambda d: d.update(failures=["failed setup"]),
                         lambda d: d["windows"][0].update(command_refusals=1)):
            data = receipt(); mutation(data)
            with self.assertRaises(RuntimeError): validate(data)

    def test_actual_draws_cache_and_pause_are_required(self):
        for changes in ({"drawn_delta": 0}, {"drawn_frames": 8}, {"interval_usec": 90},
                        {"cache": {"active": False}}, {"paused": False}, {"native_tick": 11},
                        {"actor_tick": 11}, {"frame_error": "rejected"}, {"actor_fault": "fault"}):
            data = receipt(); data["windows"][0]["samples"][0].update(changes)
            with self.assertRaises(RuntimeError): validate(data)

    def test_active_both_owners_and_frozen_source_are_required(self):
        for field in ("native_tick", "actor_tick"):
            data = receipt()
            for row in data["windows"][1]["samples"]: row[field] = 10
            with self.assertRaises(RuntimeError): validate(data)
        for field in ("source_revision", "probe_sha256", "authored_start_sha256", "producer_manifest_sha256"):
            data = receipt(); data[field] = "different"
            with self.assertRaises(RuntimeError): validate(data)

    def test_production_dimensions_and_complete_abba_are_required(self):
        for changes in ({"window_size": [640, 450]}, {"max_fps": 30}, {"native_active_core_capacity": 512},
                        {"order": [False, True]}, {"single_production_source": True}, {"display": "headless"}):
            data = receipt(); data.update(changes)
            with self.assertRaises(RuntimeError): validate(data)


if __name__ == "__main__":
    unittest.main()
