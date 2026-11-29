"""Refuse stale pause packets and failure-cleared single-step flags."""
from __future__ import annotations

import copy
import unittest

import benchmark


def witnessed(actors=True):
    # Values mirror the actual regression reproduction: Play can publish a
    # paused native packet, but only the next request/ack serial proves Pause.
    before = {"host_paused": False, "snapshot_paused": True, "pause_request_serial": 1,
              "physical_epoch": 2}
    paused = {"host_paused": True, "snapshot_paused": True, "physical_suspended": True,
              "native_failed": False, "step_pending": False, "step_requested": False,
              "pause_request_serial": 2, "pause_acknowledged_serial": 2, "world_generation": 3,
              "physical_epoch": 2, "frame_error": "", "refusal": "", "tick": 126,
              "step_serial": 0, "acknowledged_step_serial": 0,
              "physical_actor_step": 127 if actors else -1, "netgraph": {"state": "PAUSE"}}
    stepped = copy.deepcopy(paused)
    stepped.update(tick=127, step_serial=1, acknowledged_step_serial=1,
                   physical_actor_step=128 if actors else -1)
    return {"world_generation_end": 3, "lifecycle_before_pause": before,
            "lifecycle_paused": paused, "lifecycle_after_step": stepped}


class Lifecycle(unittest.TestCase):
    def test_actual_owner_protocol_accepts_ordinary_and_actor_routes(self):
        for actors in (False, True):
            benchmark._verify_lifecycle(witnessed(actors),
                                        {"overlay": True, "workload": "actors" if actors else "ordinary"})

    def test_paused_packet_does_not_replace_the_current_acknowledgement(self):
        for key, value in (("pause_acknowledged_serial", 1), ("pause_request_serial", 1)):
            data = witnessed()
            data["lifecycle_paused"][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                benchmark._verify_lifecycle(data, {"overlay": True, "workload": "actors"})

    def test_failure_cleared_flags_and_wrong_owner_cannot_masquerade_as_step_success(self):
        for key, value in (("acknowledged_step_serial", 0), ("frame_error", "cancelled_generation"),
                           ("refusal", "refused"), ("tick", 128), ("physical_actor_step", 129),
                           ("world_generation", 4), ("physical_epoch", 3), ("physical_suspended", False),
                           ("snapshot_paused", False), ("native_failed", True)):
            data = witnessed()
            data["lifecycle_after_step"][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                benchmark._verify_lifecycle(data, {"overlay": True, "workload": "actors"})

    def test_disabled_overlay_still_requires_a_healthy_pause(self):
        data = witnessed()
        data.pop("lifecycle_after_step")
        benchmark._verify_lifecycle(data, {"overlay": False, "workload": "actors"})
        data["lifecycle_paused"]["frame_error"] = "cancelled_generation"
        with self.assertRaises(ValueError):
            benchmark._verify_lifecycle(data, {"overlay": False, "workload": "actors"})


if __name__ == "__main__":
    unittest.main()
