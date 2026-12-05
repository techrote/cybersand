"""Reader arithmetic/adverse controls only; synthetic timestamps are not runtime evidence."""
from __future__ import annotations

import copy
import unittest

from reduce_scene_gallery import rendered_timing


class RenderedTimingReaderControls(unittest.TestCase):
    def specimen(self):
        display = {"rendered_viewport_pixels": [1920, 1080]}
        final = {"tick": 121, "physics_step": 480, "native_instance_id": "5", "counts": [0] * 256}
        boundary = {**final, "paused": True, "process_enabled": False,
                    "pending_authoring": 0, "native_edit_pending": False}
        frames = []
        previous = 1000000
        for index in range(150):
            # Deliberately extreme warmup values reveal accidental inclusion.
            cost = 100000 if index < 30 else index-29
            frames.append({"index": index, "phase": "warmup" if index < 30 else "sample",
                           "process_frame": 101+index, "drawn_frame": 81+index,
                           "started_usec": previous+1000, "presented_usec": previous+1000+cost,
                           "post_draw_usec": previous+200000})
            previous += 200000
        timing = {"schema": "cybersand.m5.gallery.rendered-frames.v1", "case": "reader-arithmetic-only",
                  "warmup_frames": 30, "sample_frames": 120, "screenshot_cost_included": False,
                  "owner_fps_acceptance": False, "max_fps": 0, "vsync_mode": 1,
                  "low_processor_usage_mode": False, "display_before": copy.deepcopy(display),
                  "display_after": copy.deepcopy(display), "before": copy.deepcopy(boundary),
                  "after": copy.deepcopy(boundary), "frames": frames,
                  "anchor": {"post_draw_usec": 1000000, "process_frame": 100, "drawn_frame": 80}}
        return {"display": display, "rendered_timing": timing}, {"key": timing["case"], "final": final}

    def test_complete_population_and_known_percentiles(self):
        capture, scene = self.specimen()
        result = rendered_timing(capture, scene)
        self.assertEqual(result["statistics"]["presentation_cpu_us"],
                         {"count": 120, "minimum": 1, "p50": 60, "p95": 114,
                          "p99": 119, "maximum": 120, "sum": 7260})
        self.assertEqual(result["sample_elapsed_us"], 24000000)
        self.assertEqual(result["performance_acceptance"], "NOT_EVALUATED")
        self.assertEqual(result["physical_owner_fps"], "NOT_RUN")

    def test_adverse_population_clock_and_scope(self):
        mutations = {
            "missing": lambda t: t["frames"].pop(),
            "warmup": lambda t: t["frames"][29].update(phase="sample"),
            "drawn": lambda t: t["frames"][40].update(drawn_frame=0),
            "process": lambda t: t["frames"][40].update(process_frame=0),
            "clock": lambda t: t["frames"][40].update(started_usec=1),
            "cpu": lambda t: t["frames"][40].update(presented_usec=1),
            "world": lambda t: t["after"].update(tick=122),
            "ownership": lambda t: t["after"]["counts"].__setitem__(43, 1),
            "viewport": lambda t: t["display_after"].update(rendered_viewport_pixels=[1028, 578]),
            "owner": lambda t: t.update(owner_fps_acceptance=True),
            "readback": lambda t: t.update(screenshot_cost_included=True),
        }
        for name, mutate in mutations.items():
            with self.subTest(name=name):
                capture, scene = self.specimen()
                mutate(capture["rendered_timing"])
                with self.assertRaises(ValueError):
                    rendered_timing(capture, scene)


if __name__ == "__main__":
    unittest.main()
