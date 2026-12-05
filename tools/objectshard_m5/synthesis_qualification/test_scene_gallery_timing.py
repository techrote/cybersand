"""Reader arithmetic/adverse controls only; synthetic timestamps are not runtime evidence."""
from __future__ import annotations

import copy
import unittest

from reduce_scene_gallery import live_rendered_timing, rendered_timing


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


class LiveTimingReaderControls(unittest.TestCase):
    def specimen(self, count=120):
        key = "acid-undercut" if count == 180 else "masonry-cascade"
        initial_counts, active_counts = [0] * 256, [0] * 256
        initial_counts[1], active_counts[1] = 12, 10
        if count == 180:
            active_counts = initial_counts.copy()
            active_counts[12] = 3
        initial = {"tick": 1, "physics_step": 0, "native_instance_id": "5", "counts": initial_counts}
        before = {**initial, "counts": active_counts.copy(), "paused": True, "process_enabled": False,
                  "pending_authoring": 0, "native_edit_pending": False}
        after = {**before, "tick": 1+count, "physics_step": count*4, "counts": active_counts.copy()}
        display = {"rendered_viewport_pixels": [1920,1080]}
        frames, previous = [], 1000000
        for index in range(count):
            started = previous+1000
            stepped = started+index+1
            frames.append({"index": index, "phase": key, "accepted": True,
                           "process_frame": 101+index, "drawn_frame": 81+index,
                           "tick_before": 1+index, "tick_after": 2+index, "published_tick": 2+index,
                           "physics_before": index*4, "physics_after": (index+1)*4,
                           "started_usec": started, "stepped_usec": stepped,
                           "presentation_started_usec": stepped+1, "presented_usec": stepped+18,
                           "post_draw_usec": previous+200000})
            previous += 200000
        timing = {"schema": "cybersand.m5.gallery.live-rendered-intervals.v1", "case": key,
                  "sample_intervals": count, "excluded_intervals": 0, "warmup_intervals": 0,
                  "owner_fps_acceptance": False, "screenshot_cost_included": False,
                  "max_fps": 0, "vsync_mode": 1, "low_processor_usage_mode": False,
                  "before": before, "after": after, "display_before": copy.deepcopy(display),
                  "display_after": copy.deepcopy(display), "frames": frames,
                  "anchor": {"post_draw_usec": 1000000, "process_frame": 100, "drawn_frame": 80}}
        scene = {"key": key, "intervals": count, "segments": 4, "initial": initial,
                 "final": {key: after[key] for key in ("tick","physics_step","native_instance_id","counts")},
                 "live_rendered_timing": timing}
        if count == 120:
            scene["after_support"] = {"counts": active_counts.copy()}
        return scene, {"display": display}

    def test_original_complete_populations_and_known_owner_cost(self):
        for count, p95, p99 in ((120,114,119),(180,171,179)):
            with self.subTest(count=count):
                scene, capture = self.specimen(count)
                result = live_rendered_timing(scene, capture)
                self.assertEqual(result["native_intervals"], count)
                self.assertEqual(result["selected_mechanical_steps"], count*4)
                owner = result["statistics"]["owner_call_elapsed_us"]
                self.assertEqual((owner["count"], owner["p50"], owner["p95"], owner["p99"]),
                                 (count, count//2, p95, p99))
                self.assertEqual(result["statistics"]["presentation_call_elapsed_us"]["maximum"], 17)
                self.assertEqual(result["physical_owner_fps"], "NOT_RUN")

    def test_adverse_live_owner_renderer_and_source(self):
        mutations = {
            "missing": lambda t: t["frames"].pop(),
            "skip": lambda t: t.update(excluded_intervals=1),
            "warmup": lambda t: t.update(warmup_intervals=1),
            "step": lambda t: t["frames"][40].update(tick_after=0),
            "stale": lambda t: t["frames"][40].update(published_tick=0),
            "mechanical": lambda t: t["frames"][40].update(physics_after=0),
            "renderer": lambda t: t["frames"][40].update(drawn_frame=0),
            "owner_timer": lambda t: t["frames"][40].update(stepped_usec=1),
            "concurrent_owner": lambda t: t["before"].update(process_enabled=True),
            "wrong_source": lambda t: t["before"]["counts"].__setitem__(43,1),
            "owner_acceptance": lambda t: t.update(owner_fps_acceptance=True),
        }
        for name, mutate in mutations.items():
            with self.subTest(name=name):
                scene, capture = self.specimen()
                mutate(scene["live_rendered_timing"])
                with self.assertRaises(ValueError):
                    live_rendered_timing(scene, capture)


if __name__ == "__main__":
    unittest.main()
