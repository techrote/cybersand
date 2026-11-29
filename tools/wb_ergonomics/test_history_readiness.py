"""Reject partial, synthetic and stale history in the prospective full-ring campaign."""
from __future__ import annotations

import copy
import unittest

import benchmark


def witnessed(enabled=True):
    first, last = 61_000_000, 73_000_000
    data = {"warmup_started_monotonic_usec": 1_000_000,
            "measurement_started_monotonic_usec": first,
            "measurement_ended_monotonic_usec": last,
            "warmup_elapsed_seconds": 60.0, "elapsed_seconds": 12.0}
    for label, boundary in (("start", first), ("end", last)):
        data["observer_" + label] = {"history_capacity": 96, "history_size": 96 if enabled else 0}
        for key in ("processing_cpu_usec", "sampling_cpu_usec", "draw_submission_cpu_usec",
                    "processing_calls", "sampling_calls", "draw_calls", "sample_count", "frame_observations"):
            data["observer_" + label][key] = (96 if label == "start" else 156) if enabled else 0
        data["observer_history_" + label + "_usec"] = list(range(boundary - 19_000_000, boundary + 1, 200_000)) if enabled else []
    return data


class HistoryReadiness(unittest.TestCase):
    def test_full_rolling_history_and_truly_disabled_control_are_accepted(self):
        for enabled in (False, True):
            benchmark._verify_full_history(witnessed(enabled), {"overlay": enabled})

    def test_partial_prefilled_future_stale_and_clock_mismatch_are_rejected(self):
        original = witnessed()
        cases = []
        partial = copy.deepcopy(original)
        partial["observer_start"]["history_size"] = 69
        partial["observer_history_start_usec"] = partial["observer_history_start_usec"][-69:]
        cases.append(("short original campaign", partial))
        partial_end = copy.deepcopy(original)
        partial_end["observer_end"]["history_size"] = 58
        partial_end["observer_history_end_usec"] = partial_end["observer_history_end_usec"][-58:]
        cases.append(("history reset during measurement", partial_end))
        for name, values in (("synthetic same timestamp", [61_000_000] * 96),
                             ("too-fast prefill", list(range(60_999_905, 61_000_001))),
                             ("future sample", original["observer_history_start_usec"][:-1] + [61_000_001]),
                             ("reversed samples", original["observer_history_start_usec"][::-1]),
                             ("stale samples", [t - 3_000_000 for t in original["observer_history_start_usec"]])):
            data = copy.deepcopy(original)
            data["observer_history_start_usec"] = values
            cases.append((name, data))
        for key, value in (("warmup_elapsed_seconds", 3.0), ("elapsed_seconds", 11.0),
                           ("measurement_started_monotonic_usec", 60_000_000)):
            data = copy.deepcopy(original)
            data[key] = value
            cases.append(("clock " + key, data))
        shifted = copy.deepcopy(original)
        shifted["observer_history_end_usec"] = [t - 100_000 for t in shifted["observer_history_end_usec"]]
        cases.append(("changed retained samples", shifted))
        for key, value in (("sampling_calls", 155),):
            data = copy.deepcopy(original)
            data["observer_end"][key] = value
            cases.append(("sampling count mismatch", data))
        too_few = copy.deepcopy(original)
        too_few["observer_start"]["sampling_calls"] = 95
        cases.append(("history exceeds observed sample count", too_few))
        wrong_model = copy.deepcopy(original)
        wrong_model["observer_end"]["sample_count"] = 155
        cases.append(("model sampling count mismatch", wrong_model))
        for name, data in cases:
            with self.subTest(name=name), self.assertRaises(ValueError):
                benchmark._verify_full_history(data, {"overlay": True})
        with self.assertRaises(ValueError):
            benchmark._verify_full_history(original, {"overlay": False})
        nonzero_off = witnessed(False)
        for label in ("start", "end"):
            for key in ("processing_cpu_usec", "sampling_cpu_usec", "draw_submission_cpu_usec",
                        "processing_calls", "sampling_calls", "draw_calls", "sample_count", "frame_observations"):
                nonzero_off["observer_" + label][key] = 7
        with self.assertRaises(ValueError):
            benchmark._verify_full_history(nonzero_off, {"overlay": False})
        for key in ("sample_count", "frame_observations"):
            nonzero_model = witnessed(False)
            nonzero_model["observer_end"][key] = 1
            with self.subTest(key=key), self.assertRaises(ValueError):
                benchmark._verify_full_history(nonzero_model, {"overlay": False})


if __name__ == "__main__":
    unittest.main()
